/// What the bar under an element's picture shows, by the names that the apps share, and when that was chosen.
public struct FavouriteBarChoice: Equatable, Sendable {
    public var keys: [String]
    /// In milliseconds since 1970.
    public var edited: Int64

    public init(keys: [String], edited: Int64) {
        self.keys = keys
        self.edited = edited
    }

    init?(_ value: FirestoreValue?) {
        guard case .array(let items)? = value?["keys"] else { return nil }
        var seen = Set<String>()
        keys = items.compactMap(\.text).filter { !$0.isEmpty && seen.insert($0).inserted }
        edited = value?["updatedAt"]?.whole ?? 0
    }

    var value: FirestoreValue { .map(["keys": .array(keys.map(FirestoreValue.string)), "updatedAt": .integer(edited)]) }

    /// The one chosen last, whole. A device where nothing was ever chosen takes the account's.
    static func merge(local: FavouriteBarChoice?, cloud: FavouriteBarChoice?) -> FavouriteBarChoice? {
        guard let cloud else { return local }
        guard let local, local.edited > cloud.edited else { return cloud }
        return local
    }
}
