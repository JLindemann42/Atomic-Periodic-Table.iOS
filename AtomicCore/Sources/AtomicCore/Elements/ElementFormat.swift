/// Turns the data's notation into text for a screen.
public enum ElementFormat {
    private static let superscripts: [Character: Character] = [
        "0": "⁰", "1": "¹", "2": "²", "3": "³", "4": "⁴", "5": "⁵", "6": "⁶", "7": "⁷", "8": "⁸", "9": "⁹",
        "+": "⁺", "-": "⁻", "−": "⁻",
    ]
    // The sign after the digits is a charge, "Fe^2+"; one followed by a digit is a range or a minus.
    private static let power = Pattern(#"\^([+\-−]?[0-9]+(?:[+\-−](?![0-9]))?|[+\-−])"#)

    /// "3d^10 4s^2" as "3d¹⁰ 4s²", "SO4^2-" as "SO4²⁻".
    public static func superscripted(_ text: String) -> String {
        power.replacing(in: text) { match in
            String((match.groups[1] ?? "").map { superscripts[$0] ?? $0 })
        }
    }

    /// "Fe2(SO4)3" with subscript digits. A coefficient in front, as in "2H2O", stays full size.
    public static func subscripted(formula: String) -> String {
        var previous: Character?
        var out = ""
        for c in formula {
            let isIndex = c.isASCIIDigit && previous.map { $0.isLetter || $0 == ")" || $0 == "]" } == true
            if isIndex, let digit = c.wholeNumberValue, let scalar = UnicodeScalar(0x2080 + digit) {
                // `previous` keeps the letter, so that every digit of "H12" is lowered.
                out.unicodeScalars.append(scalar)
            } else {
                out.append(c)
                previous = c
            }
        }
        return out
    }
}

/// Where an element is found, and how much of it. The data mostly leaves the unit out.
public enum Abundance: String, CaseIterable, Identifiable, Sendable {
    case earthCrust = "earth_crust"
    case earthSoils = "earth_soils"
    case urbanSoils = "urban_soils"
    case seaWater = "sea_water"
    case crustalRocks = "crustal_rocks"
    case sun
    case solarSystem = "solar_system"
    case meteorites
    case humanBody = "human_body"

    public enum Value: Equatable, Sendable {
        case missing
        /// Found, but not measured.
        case trace
        /// The unit is written in the value: "8400 mg/kg", "0.004% (by mass)".
        case complete(String)
        /// A bare number, in the reservoir's own `unitKey`.
        case bare(String)
    }

    public var id: String { rawValue }

    /// Resource key of the unit a bare number is in. The same as Android's `FieldRegistry`.
    public var unitKey: String {
        switch self {
        case .seaWater: "ai_unit_ug_per_l"
        case .sun, .solarSystem: "ai_unit_atoms_per_si"
        default: "ai_unit_mg_per_kg"
        }
    }

    public func value(in element: Element) -> Value {
        guard let text = element[field: rawValue] else { return .missing }
        if text.lowercased() == "trace" { return .trace }
        let hasUnit = text.contains { $0.isLetter || $0 == "%" }
        let shown = ElementFormat.superscripted(text)
        return hasUnit ? .complete(shown) : .bare(shown)
    }
}
