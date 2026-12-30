import AtomicCore
import Foundation
#if os(macOS)
import Security
#endif

/// What the app and its widgets tell each other, in their app group. Each part has one writer: the app the snapshot, and the
/// widgets the deck.
///
/// A build that is signed without the group has nothing in common, and the widgets then play on their own.
enum WidgetStore {
    /// Also in the entitlements of the app and of the widgets.
    private static let group = "group.com.jlindemann.science"

    static var snapshot: WidgetSnapshot? {
        get { read("widget.snapshot") }
        set { write(newValue, "widget.snapshot") }
    }

    static var deck: FlashcardDeck? {
        get { read("widget.deck") }
        set { write(newValue, "widget.deck") }
    }

    private static let defaults: UserDefaults = isShared ? UserDefaults(suiteName: group) ?? .standard : .standard

    /// Whether this build may use the group.
    private static var isShared: Bool {
        #if os(macOS)
        // Asking for the folder would give one either way, and could have macOS ask the user about it.
        guard let task = SecTaskCreateFromSelf(nil) else { return false }
        let groups = SecTaskCopyValueForEntitlement(task, "com.apple.security.application-groups" as CFString, nil) as? [String]
        return groups?.contains(group) == true
        #else
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) != nil
        #endif
    }

    private static func read<Value: Decodable>(_ key: String) -> Value? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(Value.self, from: $0) }
    }

    private static func write<Value: Encodable>(_ value: Value?, _ key: String) {
        defaults.set(value.flatMap { try? JSONEncoder().encode($0) }, forKey: key)
    }
}
