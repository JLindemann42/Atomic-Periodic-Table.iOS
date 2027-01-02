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

    /// A formula or an equation as it is printed: "Fe2(SO4)3" as "Fe₂(SO₄)₃", "SO4^2-" as "SO₄²⁻". The charges go first,
    /// as their digits are then no longer counts. Only for what is shown: what is typed, saved or synced stays plain.
    public static func formula(_ text: String) -> String { subscripted(formula: superscripted(text)) }

    /// The formulas in running text: "H2SO4 weighs 98.08 g" as "H₂SO₄ weighs 98.08 g". The rest is left as it is.
    /// The same rules as the other platforms' `FormulaText`, with the same cases in the tests.
    public static func formulas(in text: String) -> String {
        anyFormula.replacing(in: superscripted(text)) { subscripted(formula: $0.groups[0] ?? "") }
    }

    private static let anyFormula: Pattern = {
        let element = "(?:A[cglmrstu]|B[aehikr]?|C[adeflmnorsu]?|D[bsy]|E[rsu]|F[elmr]?|G[ade]|H[efgos]?|I[nr]?|Kr?|"
            + "L[airuv]|M[cdgnot]|N[abdehiop]?|O[gs]?|P[abdmortu]?|R[abefghnu]|S[bcegimnr]?|T[abcehilms]|"
            + "U|V|W|Xe|Yb?|Z[nr])"
        let unit = #"\#(element)[0-9]{0,2}"#
        let inner = #"[(\[](?:\#(unit))+[)\]][0-9]{0,2}"#
        let group = #"[(\[](?:\#(unit)|\#(inner))+[)\]][0-9]{0,2}"#
        // Two digits before a sign are a count and a charge run together, "SO42-": which is which is not known here.
        let compound = #"(?:\#(unit)|\#(group)){2,}(?:(?<![0-9]{2})|(?![+\-−]))"#
        // One element with a number is as often a nuclide or a code ("U235", "B12"), so only the molecules;
        // and not the electron shells "M18 N2".
        let molecule = #"(?<![K-Q][0-9]{1,2} )(?:[HNOF]2|O3|Cl2|Br2|I2|P4|S8)(?![+\-−])"#
        return Pattern(
            #"(?<![A-Za-z0-9_./#\\@=&?%`-])[0-9]{0,3}(?:\#(compound)|\#(molecule))(?![A-Za-z0-9_`]|\.[0-9])"#
        )
    }()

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
    case crustalRocks = "crustal_rocks"
    case seaWater = "sea_water"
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
