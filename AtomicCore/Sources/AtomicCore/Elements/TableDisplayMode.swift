import Foundation

/// What the periodic table's tiles show under the symbol. Port of the Windows app's `Table/TableDisplayMode.cs`,
/// in the order of Android's menu.
public struct TableDisplayMode: Identifiable, Hashable, Sendable {
    /// Stable. A mode is chosen by this and never by its label, which is translated.
    public let id: String
    /// Resource key of its name in the menu.
    public let labelKey: String
    /// Key in the shared files; `{unit}` stands for the temperature unit.
    let field: String
    public let isPro: Bool
    /// Added when the data holds a bare number.
    let unit: String?

    init(_ id: String, _ labelKey: String, _ field: String, isPro: Bool = false, unit: String? = nil) {
        self.id = id
        self.labelKey = labelKey
        self.field = field
        self.isPro = isPro
        self.unit = unit
    }

    public static let name = TableDisplayMode("name", "element_name_default", "element")
    public static let groups = TableDisplayMode("group", "element_groups", "element_group")
    public static let electronegativity =
        TableDisplayMode("electronegativity", "electronegativity", "element_electronegativty")

    public static let all: [TableDisplayMode] = [
        name,
        groups,
        electronegativity,
        TableDisplayMode("atomic_weight", "atomic_weight", "element_atomicmass"),
        TableDisplayMode("boiling_point", "boiling_point", "element_boiling_{unit}"),
        TableDisplayMode("melting_point", "melting_point", "element_melting_{unit}"),
        TableDisplayMode("phase", "phase_stp", "element_phase"),
        TableDisplayMode("year", "year_discovered", "element_year"),
        TableDisplayMode("fusion_heat", "fusion_heat", "element_fusion_heat"),
        TableDisplayMode("specific_heat", "specific_heat_capacity", "element_specific_heat_capacity"),
        TableDisplayMode("vaporization_heat", "vaporization_heat", "element_vaporization_heat"),
        TableDisplayMode("electrical_type", "electrical_type", "electrical_type"),
        TableDisplayMode("poisson_ratio", "poissons_ratio", "poisson_ratio", isPro: true),
        TableDisplayMode("young_modulus", "youngs_modulus", "young_modulus", isPro: true),
        TableDisplayMode("bulk_modulus", "bulk_modulus", "bulk_modulus", isPro: true),
        TableDisplayMode("shear_modulus", "shear_modulus", "shear_modulus", isPro: true),
        TableDisplayMode("superconducting_point", "superconducting_point", "superconducting_point", unit: "K"),
        TableDisplayMode("magnetic_type", "magnetic_type", "magnetic_type"),
        TableDisplayMode("resistivity", "electrical_resistivity", "resistivity"),
        TableDisplayMode("cas_number", "cas_number", "cas_number"),
        TableDisplayMode("eg_number", "eg_number", "eg_number"),
    ]

    private static let whitespace = Pattern(#"[ \t\n\r]+"#)
    // A unit in brackets right after a number: not the one in "0.449 J/(g·K)", nor the "(Cl2)" of a molecule.
    private static let trailingUnit = Pattern(#"(?<=[0-9])[ ]\(([^()]+)\)$"#)

    /// What a tile shows: "2861 (°C)" is "2861 °C", and nil means there is no figure.
    public func text(for element: Element, temperature: TemperatureUnit) -> String? {
        if self == .name { return element.name }
        let key = field.replacingToken("{unit}", with: temperature.rawValue)
        guard let raw = element[field: key] else { return nil }
        let single = TableDisplayMode.whitespace.replacing(in: raw) { _ in " " }
        let text = ElementFormat.superscripted(
            TableDisplayMode.trailingUnit.replacing(in: single) { " " + ($0.groups[1] ?? "") }
        )
        return unit.map { "\(text) \($0)" } ?? text
    }

    /// The electronegativity mode's colour, 0xRRGGBB: yellow for low values, red for high. Nil when the element has
    /// no value and keeps the plain tile. The numbers are Android's.
    public static func electronegativityColour(for element: Element) -> UInt32? {
        guard let value = element[.electronegativity].flatMap({ Double($0) }), value > 0 else { return nil }
        let green = value > 1 ? UInt32(225 / value) : 214
        return 0xFF0000 | green << 8
    }
}

private extension String {
    func replacingToken(_ token: String, with value: String) -> String {
        guard let range = range(of: token) else { return self }
        return replacingCharacters(in: range, with: value)
    }
}
