import Foundation
@testable import AtomicCore

/// Google's servers as far as the app uses them: accounts, tokens and documents, kept in memory.
final class AccountServer: @unchecked Sendable {
    private let lock = NSLock()
    private var documents: [String: [String: FirestoreValue]] = [:]
    private var versions: [String: Int] = [:]
    private(set) var requests: [URLRequest] = []
    /// What to do instead of answering, once.
    private var interruptions: [(matches: (URLRequest) -> Bool, act: () throws -> (Data, Int)?)] = []

    /// The Firebase account of each provider's proof.
    var accounts = ["google-proof": "user1", "apple-proof": "user2", "microsoft-proof": "user3"]

    static let config = FirebaseConfig(
        plist: try? PropertyListSerialization.data(
            fromPropertyList: ["API_KEY": "key", "PROJECT_ID": "atomic", "CLIENT_ID": "12-ab.apps.googleusercontent.com"],
            format: .xml, options: 0
        ),
        bundleID: "com.jlindemann.science"
    )!

    subscript(path: String) -> [String: FirestoreValue]? {
        get { lock.withLock { documents[path] } }
        set {
            lock.withLock {
                documents[path] = newValue
                versions[path, default: 0] += 1
            }
        }
    }

    /// - Parameter act: throws for no connection, gives an answer in place of the server's, or nil to go on.
    func interrupt(_ method: String, _ path: String, act: @escaping () throws -> (Data, Int)?) {
        lock.withLock {
            interruptions.append(({ $0.httpMethod == method && $0.url?.path.contains(path) == true }, act))
        }
    }

    func requests(_ method: String, _ path: String) -> [URLRequest] {
        lock.withLock { requests.filter { $0.httpMethod == method && $0.url?.path.contains(path) == true } }
    }

    var transport: AccountTransport {
        { [self] request in
            let interruption = lock.withLock { () -> (() throws -> (Data, Int)?)? in
                requests.append(request)
                guard let index = interruptions.firstIndex(where: { $0.matches(request) }) else { return nil }
                return interruptions.remove(at: index).act
            }
            let (data, status) = try interruption?() ?? answer(to: request)
            return (data, HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!)
        }
    }

    static func json(_ object: Any) -> Data { try! JSONSerialization.data(withJSONObject: object) }

    static func refusal(_ code: String, _ status: Int) -> (Data, Int) {
        (json(["error": ["status": code, "message": "It did not work out."]]), status)
    }

    // MARK: Answers

    func answer(to request: URLRequest) -> (Data, Int) {
        let url = request.url!
        let body = String(decoding: request.httpBody ?? Data(), as: UTF8.self)
        switch (request.httpMethod!, url.host!) {
        case (_, "oauth2.googleapis.com"):
            return (Self.json(["id_token": "google-proof"]), 200)
        case (_, "securetoken.googleapis.com"):
            guard let uid = body.components(separatedBy: "refresh_token=refresh-").last, accounts.values.contains(uid) else {
                return (Self.json(["error": ["message": "USER_NOT_FOUND", "status": "INVALID_ARGUMENT"]]), 400)
            }
            return (Self.json(["id_token": "token-\(uid)", "refresh_token": "refresh-\(uid)", "expires_in": "3600"]), 200)
        case (_, "identitytoolkit.googleapis.com"):
            if url.path.hasSuffix("signInWithIdp") {
                guard let uid = accounts.first(where: { body.contains($0.key) })?.value else { return Self.refusal("INVALID_ARGUMENT", 400) }
                return (Self.json([
                    "localId": uid, "idToken": "token-\(uid)", "refreshToken": "refresh-\(uid)", "expiresIn": "3600",
                    "displayName": uid == "user1" ? "Ada Example" : "", "photoUrl": "https://example.com/a.png",
                ]), 200)
            }
            if url.path.hasSuffix("accounts:delete") {
                accounts = accounts.filter { !body.contains("token-\($0.value)") }
            }
            return (Self.json([String: String]()), 200)
        default:
            return document(request, url)
        }
    }

    private func document(_ request: URLRequest, _ url: URL) -> (Data, Int) {
        lock.withLock {
            let path = url.path.components(separatedBy: "/documents/").last!
            let owner = request.value(forHTTPHeaderField: "Authorization")?.replacingOccurrences(of: "Bearer token-", with: "")
            guard path.hasSuffix("/\(owner ?? "-")"), request.httpMethod == "GET" || path.hasPrefix("users/") else {
                return Self.refusal("PERMISSION_DENIED", 403)
            }
            if request.httpMethod == "DELETE" {
                documents[path] = nil
                return (Self.json([String: String]()), 200)
            }
            let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            if request.httpMethod == "PATCH" {
                let time = query.first { $0.name == "currentDocument.updateTime" }?.value
                let exists = query.first { $0.name == "currentDocument.exists" }?.value
                if documents[path] == nil ? exists != "false" : time != "\(versions[path] ?? 0)" {
                    return Self.refusal(documents[path] == nil || exists == nil ? "FAILED_PRECONDITION" : "ALREADY_EXISTS", 400)
                }
                let sent = try! JSONDecoder().decode(FirestoreDocument.self, from: request.httpBody!)
                var fields = documents[path] ?? [:]
                for mask in query where mask.name == "updateMask.fieldPaths" {
                    let names = mask.value!.split(separator: ".").map(String.init)
                    if names.count == 1 {
                        fields[names[0]] = sent.fields[names[0]]
                    } else {
                        var map = fields[names[0]]?.fields ?? [:]
                        map[names[1]] = sent.fields[names[0]]?[names[1]]
                        fields[names[0]] = .map(map)
                    }
                }
                documents[path] = fields
                versions[path, default: 0] += 1
            }
            guard let fields = documents[path] else { return Self.refusal("NOT_FOUND", 404) }
            struct Answer: Encodable { let fields: [String: FirestoreValue], updateTime: String }
            return (try! JSONEncoder().encode(Answer(fields: fields, updateTime: "\(versions[path] ?? 0)")), 200)
        }
    }
}

final class MemoryKeys: AccountKeyStore, @unchecked Sendable {
    private let lock = NSLock()
    private var key: AccountKey?

    init(_ key: AccountKey? = nil) { self.key = key }

    func read() -> AccountKey? { lock.withLock { key } }
    func write(_ key: AccountKey?) { lock.withLock { self.key = key } }
}

/// A device with an app on it: what it has, and what it remembers about the account.
final class Device {
    var progress = PlayerProgress()
    var reading = LearnProgress()
    var study: [String: StudyCard] = [:]
    var notes: [String: String] = [:]
    var saved: [SavedResult.Kind: [SavedResult]] = [:]
    var bar: FavouriteBarChoice?
    var history: [ChatSession] = []
    var tier = Tier.pro
    var isUltimate = false
    var memory = SyncMemory()
    let keys = MemoryKeys(AccountKey(uid: "user1", refreshToken: "refresh-user1"))
    let client: AccountClient

    init(_ server: AccountServer) {
        client = AccountClient(config: AccountServer.config, keys: keys, transport: server.transport)
    }

    var data: AccountData {
        var data = AccountData(progress: progress, reading: reading, study: study)
        data.notes = notes
        data.saved = saved
        data.favouriteBar = bar
        data.chats = history.compactMap(ChatRecord.init)
        data.licences.tiers["ios"] = tier.rawValue
        data.licences.isUltimate = isUltimate
        return data
    }

    /// - Parameter during: what the user does while it is under way.
    @discardableResult
    func sync(during: () -> Void = {}) async throws -> AccountData {
        let local = data
        let remembered = Remembered()
        do {
            let outcome = try await client.sync(local, memory: memory) { await remembered.keep($0) }
            during()
            memory = outcome.memory
            progress.take(outcome.merged, since: local)
            reading.take(outcome.merged)
            study.merge(outcome.merged.study, uniquingKeysWith: StudyCard.newer)
            notes = outcome.merged.notes
            saved = outcome.merged.saved
            bar = outcome.merged.favouriteBar
            for news in ChatRecord.news(in: outcome.merged.chats, for: history) {
                history.removeAll { $0.id == news.id }
                history.append(news)
            }
            return outcome.merged
        } catch {
            if let memory = await remembered.memory { self.memory = memory }
            throw error
        }
    }

    private actor Remembered {
        var memory: SyncMemory?
        func keep(_ memory: SyncMemory) { self.memory = memory }
    }
}
