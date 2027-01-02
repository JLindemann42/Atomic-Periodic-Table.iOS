import Foundation

/// Sends a request and gives what comes back. The tests have one that needs no network.
public typealias AccountTransport = @Sendable (URLRequest) async throws -> (Data, HTTPURLResponse)

public struct AccountProfile: Codable, Equatable, Sendable {
    public enum Provider: String, Codable, Sendable { case google, microsoft, apple }

    public let uid: String
    /// How they signed in.
    public var provider: Provider
    public var name: String?
    public var email: String?
    public var photo: URL?

    public init(uid: String, provider: Provider = .google, name: String? = nil, email: String? = nil, photo: URL? = nil) {
        self.uid = uid
        self.provider = provider
        self.name = name
        self.email = email
        self.photo = photo
    }
}

struct AccountSession: Sendable {
    let uid: String
    /// Shown with every request, for an hour.
    let token: String
    /// Gives a new token, until the user signs out.
    let refreshToken: String
    let expires: Date

    func isFresh(at now: Date) -> Bool { now < expires.addingTimeInterval(-5 * 60) }
}

/// The calls to Google, Firebase's accounts and Firestore. They are plain web requests, as in the Windows app, so
/// that the app needs no other libraries.
struct FirebaseServer: Sendable {
    let config: FirebaseConfig
    let send: AccountTransport

    // MARK: Accounts

    private struct Tokens: Decodable {
        let localId, idToken, refreshToken, expiresIn, displayName, email, photoUrl: String?
        let needConfirmation: Bool?
    }

    func signIn(_ proof: SignInProof, now: Date) async throws -> (AccountSession, AccountProfile) {
        struct Request: Encodable {
            var postBody: String?
            var requestUri = "http://localhost"
            var sessionId: String?
            let returnSecureToken = true
        }
        var request = Request()
        let provider: AccountProfile.Provider
        var givenName: String?
        switch proof {
        case .google(let asked, let callback):
            struct Answer: Decodable { let id_token: String }
            let answer: Answer = try await call(form(URL(string: "https://oauth2.googleapis.com/token"), [
                ("code", try asked.code(from: callback)), ("client_id", config.clientID), ("code_verifier", asked.verifier),
                ("grant_type", "authorization_code"), ("redirect_uri", asked.redirect),
            ]))
            provider = .google
            request.postBody = Self.encoded([("id_token", answer.id_token), ("providerId", "google.com")])
        case .microsoft(let asked, let callback):
            provider = .microsoft
            request.requestUri = try asked.answer(from: callback)
            request.sessionId = asked.session.raw
        case .apple(let token, let nonce, let name, _):
            var fields = [("id_token", token), ("providerId", "apple.com"), ("nonce", nonce.raw)]
            if let name, let user = Self.user(name) {
                fields.append(("user", user))
                givenName = name.formatted()
            }
            provider = .apple
            request.postBody = Self.encoded(fields)
        }
        let tokens: Tokens = try await call(identity("v1/accounts:signInWithIdp", request))
        if tokens.needConfirmation == true { throw AccountError.otherSignIn }
        guard let uid = tokens.localId, let token = tokens.idToken, let refreshToken = tokens.refreshToken else {
            throw AccountError.refused("no token")
        }
        let session = AccountSession(
            uid: uid, token: token, refreshToken: refreshToken, expires: now.addingTimeInterval(Self.seconds(tokens.expiresIn))
        )
        func text(_ value: String?) -> String? { value?.isEmpty == false ? value : nil }
        let profile = AccountProfile(
            uid: uid, provider: provider, name: text(tokens.displayName) ?? text(givenName), email: text(tokens.email),
            photo: text(tokens.photoUrl).flatMap { URL(string: $0) }
        )
        return (session, profile)
    }

    func refresh(uid: String, refreshToken: String, now: Date) async throws -> AccountSession {
        struct Answer: Decodable {
            let id_token: String
            let refresh_token, expires_in: String?
        }
        let answer: Answer = try await call(form(
            keyed("https://securetoken.googleapis.com/v1/token"), [("grant_type", "refresh_token"), ("refresh_token", refreshToken)]
        ))
        return AccountSession(
            uid: uid, token: answer.id_token, refreshToken: answer.refresh_token ?? refreshToken,
            expires: now.addingTimeInterval(Self.seconds(answer.expires_in))
        )
    }

    func deleteAccount(_ session: AccountSession) async throws {
        struct Request: Encodable { let idToken: String }
        _ = try await data(identity("v1/accounts:delete", Request(idToken: session.token)))
    }

    /// Ends Atomic's connection with somebody's Apple account.
    func revokeApple(code: String, _ session: AccountSession) async throws {
        struct Request: Encodable {
            let providerId = "apple.com"
            let tokenType = "CODE"
            let token, idToken: String
        }
        _ = try await data(identity("v2/accounts:revokeToken", Request(token: code, idToken: session.token)))
    }

    // MARK: Documents

    private func url(of document: String, _ query: [(String, String)] = []) -> URL? {
        let base = "https://firestore.googleapis.com/v1/projects/\(config.projectID)/databases/(default)/documents/\(document)"
        return URL(string: query.isEmpty ? base : "\(base)?\(Self.encoded(query))")
    }

    /// Nil when there is no such document yet. That is not the same as not being able to read it, which is an error.
    func read(_ document: String, _ session: AccountSession) async throws -> FirestoreDocument? {
        do {
            let found: FirestoreDocument = try await call(authorized(blank(url(of: document)), session))
            return found
        } catch let error as Refusal where error.status == 404 {
            return nil
        }
    }

    /// Changes `fields` of a document and nothing else in it.
    /// - Parameter known: the document as it was read. Written only if nobody else has done so since, and otherwise
    ///   throws a `Refusal` that `isOutdated`.
    func write(
        _ fields: [String: FirestoreValue], to document: String, known: FirestoreDocument?, _ session: AccountSession
    ) async throws -> FirestoreDocument {
        struct Body: Encodable { let fields: [String: FirestoreValue] }
        // Without a mask the whole document would be replaced, with everything that the other apps keep in it.
        precondition(!fields.isEmpty)
        var query = fields.keys.sorted().map { ("updateMask.fieldPaths", $0) }
        // The answer is the document. Only the time of it is of use.
        query.append(("mask.fieldPaths", "lastUpdated"))
        if let time = known?.updateTime {
            query.append(("currentDocument.updateTime", time))
        } else {
            query.append(("currentDocument.exists", "false"))
        }
        var request = blank(url(of: document, query), method: "PATCH")
        request?.httpBody = try JSONEncoder().encode(Body(fields: Self.nested(fields)))
        request?.setValue("application/json", forHTTPHeaderField: "Content-Type")
        return try await call(authorized(request, session))
    }

    func delete(_ document: String, _ session: AccountSession) async throws {
        _ = try await data(authorized(blank(url(of: document), method: "DELETE"), session))
    }

    /// "learn.entries" as the map `learn` with `entries` in it, as a document has it.
    static func nested(_ fields: [String: FirestoreValue]) -> [String: FirestoreValue] {
        var nested: [String: FirestoreValue] = [:]
        for (path, value) in fields {
            let names = path.split(separator: ".", maxSplits: 1).map(String.init)
            if names.count == 1 {
                nested[path] = value
            } else {
                var map = nested[names[0]]?.fields ?? [:]
                map[names[1]] = value
                nested[names[0]] = .map(map)
            }
        }
        return nested
    }

    // MARK: Requests

    /// An answer that is not the wanted one.
    struct Refusal: Error, Equatable {
        let status: Int
        /// "TOKEN_EXPIRED", "PERMISSION_DENIED".
        let code: String

        /// Another device has written the document since it was read.
        var isOutdated: Bool { ["FAILED_PRECONDITION", "ALREADY_EXISTS", "ABORTED"].contains(code) }

        /// The refresh token has no use any more: the account is gone or was signed out everywhere.
        var endsSession: Bool {
            ["TOKEN_EXPIRED", "USER_DISABLED", "USER_NOT_FOUND", "INVALID_REFRESH_TOKEN", "MISSING_REFRESH_TOKEN"].contains(code)
        }
    }

    private func blank(_ url: URL?, method: String = "GET") -> URLRequest? {
        guard let url else { return nil }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 30)
        request.httpMethod = method
        request.setValue(config.bundleID, forHTTPHeaderField: "X-Ios-Bundle-Identifier")
        return request
    }

    private func keyed(_ address: String) -> URL? { URL(string: "\(address)?\(Self.encoded([("key", config.apiKey)]))") }

    private func identity(_ path: String, _ body: some Encodable) throws -> URLRequest? {
        var request = blank(keyed("https://identitytoolkit.googleapis.com/\(path)"), method: "POST")
        request?.httpBody = try JSONEncoder().encode(body)
        request?.setValue("application/json", forHTTPHeaderField: "Content-Type")
        return request
    }

    private func form(_ url: URL?, _ fields: [(String, String)]) -> URLRequest? {
        var request = blank(url, method: "POST")
        request?.httpBody = Data(Self.encoded(fields).utf8)
        request?.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        return request
    }

    private func authorized(_ request: URLRequest?, _ session: AccountSession) -> URLRequest? {
        var request = request
        request?.setValue("Bearer \(session.token)", forHTTPHeaderField: "Authorization")
        return request
    }

    private func call<Answer: Decodable>(_ request: URLRequest?) async throws -> Answer {
        try JSONDecoder().decode(Answer.self, from: await data(request))
    }

    private func data(_ request: URLRequest?) async throws -> Data {
        guard let request else { throw URLError(.badURL) }
        let (data, response) = try await send(request)
        guard (200..<300).contains(response.statusCode) else {
            throw Refusal(status: response.statusCode, code: Self.code(in: data) ?? "HTTP \(response.statusCode)")
        }
        return data
    }

    /// Google's servers have two ways of saying what is wrong: `{"error": {"status": …, "message": …}}`, where accounts
    /// have the name in the message and documents in the status, and `{"error": "invalid_grant"}`.
    static func code(in data: Data) -> String? {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        guard let error = object["error"] as? [String: Any] else { return object["error"] as? String }
        let message = (error["message"] as? String ?? "").prefix { $0.isUppercase || $0 == "_" }
        return message.count > 3 ? String(message) : error["status"] as? String
    }

    private static let unreserved = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")

    /// Written out in full, because a "+" that is left as it is would be read as a space.
    static func encoded(_ fields: [(String, String)]) -> String {
        fields.map { name, value in
            "\(name)=\(value.addingPercentEncoding(withAllowedCharacters: unreserved) ?? "")"
        }
        .joined(separator: "&")
    }

    private static func seconds(_ text: String?) -> TimeInterval { text.flatMap { TimeInterval($0) } ?? 3600 }

    /// The name as Apple's own web sign-in would have sent it.
    private static func user(_ name: PersonNameComponents) -> String? {
        struct User: Encodable {
            struct Name: Encodable { let firstName, lastName: String? }
            let name: Name
        }
        guard name.givenName?.isEmpty == false || name.familyName?.isEmpty == false else { return nil }
        let user = User(name: User.Name(firstName: name.givenName, lastName: name.familyName))
        return (try? JSONEncoder().encode(user)).map { String(decoding: $0, as: UTF8.self) }
    }
}
