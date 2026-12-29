import Foundation

/// What Firebase's console gives for an iOS app, in `GoogleService-Info.plist`. None of it is secret: it names the
/// project, and the database's rules decide who may read what.
public struct FirebaseConfig: Equatable, Sendable {
    let apiKey: String
    let projectID: String
    /// Google's name for this app when somebody signs in, "1234-abc.apps.googleusercontent.com".
    let clientID: String
    /// Sent along, because the key can be limited to this app.
    let bundleID: String

    /// Nil when something is missing: the app then goes without signing in.
    public init?(plist: Data?, bundleID: String) {
        guard let plist, let values = try? PropertyListSerialization.propertyList(from: plist, format: nil) as? [String: Any] else { return nil }
        func value(_ key: String) -> String? { (values[key] as? String)?.trimmed }
        guard let apiKey = value("API_KEY"), !apiKey.isEmpty, let projectID = value("PROJECT_ID"), !projectID.isEmpty,
              let clientID = value("CLIENT_ID"), clientID.hasSuffix(FirebaseConfig.clientSuffix) else { return nil }
        self.apiKey = apiKey
        self.projectID = projectID
        self.clientID = clientID
        self.bundleID = bundleID
    }

    private static let clientSuffix = ".apps.googleusercontent.com"

    /// Where Google sends the user back to: the client ID the other way round, "com.googleusercontent.apps.1234-abc".
    public var callbackScheme: String { "com.googleusercontent.apps.\(clientID.dropLast(FirebaseConfig.clientSuffix.count))" }
}
