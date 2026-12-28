/// One isotope of an element. The data spreads them over numbered keys: `iso_3`, `iso_half_3`, `iso_N_3`.
public struct Isotope: Identifiable, Equatable, Sendable {
    /// "Fe-56".
    public let name: String
    public let massNumber: Int?
    public let protons: String?
    public let neutrons: String?
    /// In u, without the unit.
    public let mass: String?
    public let halfLife: String?
    public let decay: String?

    public var id: String { name }

    public var isStable: Bool {
        decay?.lowercased().hasSuffix("stable") == true
    }

    static func all(in fields: [String: JSONValue]) -> [Isotope] {
        // The numbers have gaps in some elements, so counting up until one is missing would lose the rest.
        let slots = fields.keys.compactMap { $0.hasPrefix("iso_") ? Int($0.dropFirst(4)) : nil }.sorted()
        var seen = Set<String>()
        return slots.compactMap { slot in
            guard let name = fields["iso_\(slot)"]?.text, seen.insert(name).inserted else { return nil }
            func text(_ key: String) -> String? { fields["\(key)_\(slot)"]?.text }
            return Isotope(
                name: name,
                massNumber: text("iso_A").flatMap { Int($0) },
                protons: text("iso_Z"),
                neutrons: text("iso_N"),
                mass: text("iso_mass"),
                halfLife: text("iso_half"),
                decay: text("decay_type")
            )
        }
    }
}
