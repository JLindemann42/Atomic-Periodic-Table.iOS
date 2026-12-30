import Foundation

/// What a tap on a widget opens, as the address that the system hands to the app. The scheme is not registered, so only
/// the app's own widgets can send one.
public enum WidgetLink: Hashable, Sendable {
    /// By its key.
    case element(String)
    /// Ask Atomic, with a question that it answers at once.
    case ask(String?)
    case table, games, molarMass
    /// One of the games, by its key.
    case game(String)
    case learn
    /// A guide or an article, by its id.
    case entry(String)

    private static let scheme = "atomic-widget"
    private static let question = "q"

    public var url: URL {
        var parts = URLComponents()
        parts.scheme = Self.scheme
        switch self {
        case .element(let key):
            parts.host = "element"
            parts.path = "/" + key
        case .ask(let text):
            parts.host = "ask"
            if let text { parts.queryItems = [URLQueryItem(name: Self.question, value: text)] }
        case .table: parts.host = "table"
        case .games: parts.host = "games"
        case .molarMass: parts.host = "molar-mass"
        case .game(let key):
            parts.host = "game"
            parts.path = "/" + key
        case .learn: parts.host = "learn"
        case .entry(let id):
            parts.host = "entry"
            parts.path = "/" + id
        }
        // Each is made of a scheme and a host, which always is an address.
        return parts.url!
    }

    public init?(_ url: URL) {
        guard url.scheme == Self.scheme, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        let key = String(parts.path.dropFirst())
        switch parts.host {
        case "element" where !key.isEmpty: self = .element(key)
        case "game" where !key.isEmpty: self = .game(key)
        case "entry" where !key.isEmpty: self = .entry(key)
        case "learn": self = .learn
        case "ask": self = .ask(parts.queryItems?.first { $0.name == Self.question }?.value)
        case "table": self = .table
        case "games": self = .games
        case "molar-mass": self = .molarMass
        default: return nil
        }
    }
}
