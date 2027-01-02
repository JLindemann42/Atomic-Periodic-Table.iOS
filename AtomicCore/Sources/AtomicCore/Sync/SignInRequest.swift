import CryptoKit
import Foundation

/// One attempt at signing in with Google in the browser: OAuth 2.0 with a code and PKCE, for an app that has no
/// secret to keep.
public struct GoogleSignInRequest: Sendable {
    let config: FirebaseConfig
    /// Only this app knows it, so a code that somebody else gets hold of is of no use to them.
    let verifier: String
    /// Comes back with the answer, which shows that the answer is to this request.
    let state: String

    public init(config: FirebaseConfig) {
        self.init(config: config, verifier: Nonce.random(), state: Nonce.random())
    }

    init(config: FirebaseConfig, verifier: String, state: String) {
        self.config = config
        self.verifier = verifier
        self.state = state
    }

    /// How the sign-in window knows that Google is finished.
    public var callbackScheme: String { config.callbackScheme }

    var redirect: String { "\(config.callbackScheme):/oauth2redirect" }

    public var url: URL? {
        var parts = URLComponents(string: "https://accounts.google.com/o/oauth2/v2/auth")
        parts?.queryItems = [
            URLQueryItem(name: "client_id", value: config.clientID),
            URLQueryItem(name: "redirect_uri", value: redirect),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "scope", value: "openid email profile"),
            URLQueryItem(name: "code_challenge", value: Data(SHA256.hash(data: Data(verifier.utf8))).base64URL),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "state", value: state),
            // Somebody with several Google accounts has to be able to choose the one the other devices use.
            URLQueryItem(name: "prompt", value: "select_account"),
        ]
        return parts?.url
    }

    /// The code in Google's answer.
    func code(from callback: URL) throws -> String {
        let items = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func value(_ name: String) -> String? { items.first { $0.name == name }?.value }
        guard callback.scheme?.lowercased() == config.callbackScheme.lowercased(), value("state") == state else {
            throw AccountError.answerToAnother
        }
        if value("error") == "access_denied" { throw AccountError.cancelled }
        guard let code = value("code"), !code.isEmpty else { throw AccountError.refused(value("error") ?? "no code") }
        return code
    }
}

/// One attempt at signing in with Microsoft in the browser. Microsoft only answers a server that has a secret, which is
/// Firebase's: its page asks Microsoft and sends the answer on to this app, as it does for Firebase's own library.
public struct MicrosoftSignInRequest: Sendable {
    let config: FirebaseConfig
    /// The page only gets its hash. Firebase wants the number itself with the answer, so that the answer is of no use to
    /// anybody else.
    let session: Nonce
    /// Comes back with the answer, which shows that the answer is to this request.
    let event: String

    public init(config: FirebaseConfig) {
        self.init(config: config, session: Nonce(), event: Nonce.random())
    }

    init(config: FirebaseConfig, session: Nonce, event: String) {
        self.config = config
        self.session = session
        self.event = event
    }

    /// How the sign-in window knows that the page is finished.
    public var callbackScheme: String { config.callbackScheme }

    public var url: URL? {
        URL(string: "https://\(config.projectID).firebaseapp.com/__/auth/handler?" + FirebaseServer.encoded([
            ("apiKey", config.apiKey),
            ("authType", "signInWithRedirect"),
            ("providerId", "microsoft.com"),
            ("clientId", config.clientID),
            ("ibi", config.bundleID),
            ("sessionId", session.hash),
            ("eventId", event),
            ("v", "Atomic"),
            // Somebody with several Microsoft accounts has to be able to choose the one the other devices use.
            ("customParameters", #"{"prompt":"select_account"}"#),
        ]))
    }

    /// The address with Microsoft's answer, which Firebase takes as the proof.
    func answer(from callback: URL) throws -> String {
        func value(_ name: String, in address: URL?) -> String? {
            address.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false)?.queryItems }?.first { $0.name == name }?.value
        }
        guard callback.scheme?.lowercased() == config.callbackScheme.lowercased() else { throw AccountError.answerToAnother }
        let link = value("deep_link_id", in: callback).flatMap { URL(string: $0) }
        if let error = value("firebaseError", in: link) {
            struct Failure: Decodable { let code: String }
            let code = (try? JSONDecoder().decode(Failure.self, from: Data(error.utf8)))?.code ?? "no answer"
            if ["auth/user-cancelled", "auth/web-context-cancelled"].contains(code) { throw AccountError.cancelled }
            throw AccountError.refused(code)
        }
        guard value("eventId", in: link) == event, value("authType", in: link) == "signInWithRedirect" else {
            throw AccountError.answerToAnother
        }
        guard let answer = value("link", in: link), !answer.isEmpty else { throw AccountError.refused("no answer") }
        return answer
    }
}

/// A number that is used once. Apple's sign-in is asked with its hash and answers with it, and Firebase compares.
public struct Nonce: Sendable {
    public let raw: String

    public init() { raw = Nonce.random() }

    public var hash: String { SHA256.hash(data: Data(raw.utf8)).map { String(format: "%02x", $0) }.joined() }

    /// 43 letters, digits, "-" and "_" from 256 random bits.
    static func random() -> String {
        // Swift's own generator is the system's, which is made for keys.
        Data((0..<32).map { _ in UInt8.random(in: .min ... .max) }).base64URL
    }
}

extension Data {
    var base64URL: String {
        base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}

/// What somebody has signed in with.
public enum SignInProof: Sendable {
    case google(GoogleSignInRequest, callback: URL)
    case microsoft(MicrosoftSignInRequest, callback: URL)
    /// - Parameters:
    ///   - name: only given the first time, so it has to be passed on then.
    ///   - code: with it Firebase can end the connection when the account is deleted.
    case apple(token: String, nonce: Nonce, name: PersonNameComponents?, code: String?)
}

public enum AccountError: Error, Equatable {
    case cancelled
    case signedOut
    /// The address already has an account with another way of signing in.
    case otherSignIn
    /// The proof belongs to another account than the one that is signed in.
    case otherAccount
    /// An answer in the browser that this app did not ask for.
    case answerToAnother
    /// Another device wrote at the same time, again and again.
    case busy
    /// By the server's own name for it.
    case refused(String)
}
