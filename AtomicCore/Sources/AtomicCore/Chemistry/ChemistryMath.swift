import Foundation

/// How many atoms of each element a formula holds, in the order they are first written.
public struct AtomCounts: Equatable, Sendable {
    public private(set) var symbols: [String] = []
    private var counts: [String: Int] = [:]

    public init() {}

    public subscript(symbol: String) -> Int? { counts[symbol] }

    public var byElement: [String: Int] { counts }

    /// False when the sum does not fit.
    mutating func add(_ symbol: String, _ count: Int) -> Bool {
        guard let existing = counts[symbol] else {
            symbols.append(symbol)
            counts[symbol] = count
            return true
        }
        let (sum, overflow) = existing.addingReportingOverflow(count)
        counts[symbol] = sum
        return !overflow
    }

    /// Adds `other`, `multiplier` times. False when the result does not fit.
    mutating func add(_ other: AtomCounts, times multiplier: Int) -> Bool {
        for symbol in other.symbols {
            guard let count = multiply(other.counts[symbol] ?? 0, multiplier), add(symbol, count) else { return false }
        }
        return true
    }
}

/// One element's share of a compound's mass.
public struct CompositionPart: Equatable, Identifiable, Sendable {
    public let symbol: String
    public let count: Int
    public let mass: Double
    public let percent: Double
    public var id: String { symbol }
}

/// A parsed formula with its molar mass and what each element contributes.
public struct FormulaResult: Equatable, Sendable {
    public let formula: String
    public let molarMass: Double
    public let parts: [CompositionPart]
}

/// Formula masses, neutron counts and mole conversions. Port of Android's `ai/data/ChemistryMath.kt`.
public enum ChemistryMath {
    /// Particles per mole.
    public static let avogadro = 6.02214076e23

    private static let subscripts = Array("₀₁₂₃₄₅₆₇₈₉")
    private static let hydrate: Character = "·"
    private static let stateAnnotation = Pattern(#"\s*\((?:s|l|g|aq)\)\s*$"#, ignoringCase: true)

    /// Parses a formula and computes its molar mass.
    ///
    /// - Parameter atomicMass: the atomic mass for a symbol, or nil when there is no such element.
    /// - Returns: nil when the formula cannot be read or names an unknown element.
    public static func parseFormula(_ raw: String, atomicMass: (String) -> Double?) -> FormulaResult? {
        let formula = normalise(raw)
        if let result = strictParse(formula, atomicMass) { return result }

        // "h2so4" is typed far more often than "H2SO4", so the capitals are recovered before giving up, but
        // only when there is a digit: symbols tile ordinary words, and "percentage" is P-Er-Ce-N-Ta-Ge.
        guard formula.contains(where: \.isASCIIDigit),
              let fixed = recapitalise(formula, isKnown: { atomicMass($0) != nil }) else { return nil }
        return strictParse(fixed, atomicMass)
    }

    /// Atom counts alone. The balancer needs no masses, and an element without one can still be balanced.
    public static func elementCounts(_ raw: String, isKnown: (String) -> Bool) -> AtomCounts? {
        let formula = normalise(strippingState(raw))
        if let counts = countAtoms(formula), counts.symbols.allSatisfy(isKnown) { return counts }
        guard formula.contains(where: \.isASCIIDigit),
              let fixed = recapitalise(formula, isKnown: isKnown),
              let counts = countAtoms(fixed), counts.symbols.allSatisfy(isKnown) else { return nil }
        return counts
    }

    /// Drops a phase: `H2O(l)`, `NaCl (aq)`. `(OH)` and `(SO4)` are structure and stay.
    public static func strippingState(_ raw: String) -> String {
        stateAnnotation.replacing(in: raw.trimmed) { _ in "" }.trimmed
    }

    /// Neutrons in a nuclide, or nil when the mass number is below the proton count.
    public static func neutrons(massNumber: Int, atomicNumber: Int) -> Int? {
        massNumber >= atomicNumber ? massNumber - atomicNumber : nil
    }

    public static func particles(inMoles moles: Double) -> Double { moles * avogadro }

    public static func moles(ofParticles particles: Double) -> Double { particles / avogadro }

    public static func moles(grams: Double, molarMass: Double) -> Double? { molarMass > 0 ? grams / molarMass : nil }

    /// Weighted mean atomic mass. Abundances may be percentages or fractions.
    public static func averageAtomicMass(_ isotopes: [(mass: Double, abundance: Double)]) -> Double? {
        let total = isotopes.reduce(0) { $0 + $1.abundance }
        guard total > 0 else { return nil }
        return isotopes.reduce(0) { $0 + $1.mass * $1.abundance } / total
    }

    // MARK: - Parsing

    private static func strictParse(_ formula: String, _ atomicMass: (String) -> Double?) -> FormulaResult? {
        guard let counts = countAtoms(formula) else { return nil }
        var masses: [(symbol: String, count: Int, mass: Double)] = []
        for symbol in counts.symbols {
            guard let count = counts[symbol], let mass = atomicMass(symbol) else { return nil }
            masses.append((symbol, count, mass * Double(count)))
        }
        let total = masses.reduce(0) { $0 + $1.mass }
        guard total > 0 else { return nil }
        return FormulaResult(formula: formula, molarMass: total, parts: masses.map {
            CompositionPart(symbol: $0.symbol, count: $0.count, mass: $0.mass, percent: $0.mass / total * 100)
        })
    }

    /// Left to right, the longest known symbol first: "h2so4" is H, S, O and not "So".
    private static func recapitalise(_ formula: String, isKnown: (String) -> Bool) -> String? {
        let characters = Array(formula)
        guard !characters.isEmpty else { return nil }
        var out = ""
        var i = 0
        while i < characters.count {
            let c = characters[i]
            if c.isASCIIDigit || c == "(" || c == ")" || c == hydrate {
                out.append(c)
                i += 1
                continue
            }
            guard c.isLetter else { return nil }
            let one = c.uppercased()
            if i + 1 < characters.count, characters[i + 1].isLetter, isKnown(one + characters[i + 1].lowercased()) {
                out += one + characters[i + 1].lowercased()
                i += 2
            } else if isKnown(one) {
                out += one
                i += 1
            } else {
                return nil
            }
        }
        return out
    }

    /// Splits on the hydrate separator; the 5 of "5H2O" multiplies its whole segment.
    private static func countAtoms(_ formula: String) -> AtomCounts? {
        guard formula.contains(hydrate) else { return countSegment(Array(formula)[...]) }
        var total = AtomCounts()
        for part in formula.split(separator: hydrate, omittingEmptySubsequences: false) {
            var segment = Array(part)[...]
            let multiplier = readNumber(&segment) ?? 1
            guard !segment.isEmpty, let counts = countSegment(segment), total.add(counts, times: multiplier) else { return nil }
        }
        return total
    }

    private static func countSegment(_ formula: ArraySlice<Character>) -> AtomCounts? {
        guard let first = formula.first, first.isUppercase || first == "(" else { return nil }
        var rest = formula
        // The groups being read, innermost last. The first is the formula itself.
        var groups = [AtomCounts()]
        while let c = rest.popFirst() {
            if c == "(" {
                groups.append(AtomCounts())
            } else if c == ")" {
                guard groups.count > 1 else { return nil }
                let group = groups.removeLast()
                guard groups[groups.count - 1].add(group, times: readNumber(&rest) ?? 1) else { return nil }
            } else if c.isUppercase {
                var symbol = String(c)
                if let next = rest.first, next.isLowercase {
                    symbol.append(next)
                    rest.removeFirst()
                }
                guard groups[groups.count - 1].add(symbol, readNumber(&rest) ?? 1) else { return nil }
            } else {
                return nil
            }
        }
        guard groups.count == 1, !groups[0].symbols.isEmpty else { return nil }
        return groups[0]
    }

    /// Takes the digits in front. Nil when there are none, or for a number past Kotlin's `Int`.
    private static func readNumber(_ text: inout ArraySlice<Character>) -> Int? {
        let digits = text.prefix(while: \.isASCIIDigit)
        text.removeFirst(digits.count)
        return Int32(String(digits)).map { Int($0) }
    }

    /// Folds out subscripts and spaces. `*` is the same separator as `·`.
    private static func normalise(_ raw: String) -> String {
        var out = ""
        for c in raw {
            if let digit = subscripts.firstIndex(of: c) {
                out += String(digit)
            } else if c == hydrate || c == "*" {
                out.append(hydrate)
            } else if c.isLetter || c.isASCIIDigit || c == "(" || c == ")" {
                out.append(c)
            }
        }
        return out
    }
}
