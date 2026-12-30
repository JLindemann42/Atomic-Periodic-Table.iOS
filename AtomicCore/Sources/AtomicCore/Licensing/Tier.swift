/// What the store has granted. PRO+ includes PRO. The raw values are shared with the other Atomic apps through the
/// account document, so they must not change.
public enum Tier: String, CaseIterable, Codable, Comparable, Sendable {
    case free
    case pro
    case proPlus = "pro+"

    public static func < (a: Tier, b: Tier) -> Bool {
        allCases.firstIndex(of: a)! < allCases.firstIndex(of: b)!
    }

    public var hasPro: Bool { self >= .pro }
}
