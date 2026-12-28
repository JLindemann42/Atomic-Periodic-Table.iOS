import Foundation

/// Balances a chemical equation with exact rational arithmetic. Port of Android's
/// `ai/data/EquationBalancer.kt`; `span`, which cuts an equation out of a question, waits for Ask Atomic.
public enum EquationBalancer {
    /// One term before balancing.
    public struct Species: Equatable, Sendable {
        public let formula: String
        public let counts: AtomCounts
    }

    /// One term of a balanced equation.
    public struct Term: Equatable, Sendable {
        public let coefficient: Int
        public let formula: String
    }

    /// The proof that both sides agree on an element.
    public struct Tally: Equatable, Identifiable, Sendable {
        public let symbol: String
        public let left: Int
        public let right: Int
        public var id: String { symbol }
    }

    public struct Balanced: Equatable, Sendable {
        public let reactants: [Term]
        public let products: [Term]
        public let tally: [Tally]
    }

    public enum Failure: Error, Equatable, Sendable {
        /// The element is on one side only, so no coefficients can fix it.
        case oneSidedElement(String)
        /// Only all-zero coefficients solve it.
        case noSolution
        /// Several independent balances exist, as in `CO + O2 + H2 -> CO2 + H2O`; any one would be a guess.
        case underdetermined
        /// A coefficient past `maxCoefficient`, too many species, or numbers that do not fit.
        case tooLarge
    }

    public enum Parsed: Equatable, Sendable {
        case sides(reactants: [Species], products: [Species])
        /// The normal state while somebody is still typing, so not an error.
        case noArrow
        /// An arrow, but a side does not read as formulas.
        case notAnEquation
        case tooManySpecies
    }

    public static let maxSpecies = 12
    public static let maxCoefficient = 1000

    /// Where a side stops being read at all, so that prose full of `+` never becomes a huge matrix.
    private static let parseCeiling = 40

    /// A bare `=` is an arrow, but `==`, `<=`, `>=` and `!=` are comparisons.
    static let arrow = Pattern(#"(?:<->|-{1,2}>|=>|→|⇌|⇄|⟶|(?<![<>=!])=(?![=>]))"#)

    /// A `+` that separates has a space beside it: `Na+` is a charge.
    private static let plus = Pattern(#"\s\+\s|\s\+|\+\s"#)
    private static let leadingCoefficient = Pattern(#"^[0-9]+\s*(?=[A-Za-z(])"#)

    public static func parse(_ raw: String, isKnown: (String) -> Bool) -> Parsed {
        guard let match = arrow.first(in: raw) else { return .noArrow }
        guard let left = side(String(raw[..<match.range.lowerBound]), isKnown),
              let right = side(String(raw[match.range.upperBound...]), isKnown),
              !left.isEmpty, !right.isEmpty else { return .notAnEquation }
        guard left.count + right.count <= maxSpecies else { return .tooManySpecies }
        return .sides(reactants: left, products: right)
    }

    /// Words in front of the first formula are dropped, so "balance this: Fe + O2" is read. After it, a term
    /// that does not parse fails the side: half an equation is worse than none.
    private static func side(_ raw: String, _ isKnown: (String) -> Bool) -> [Species]? {
        var species: [Species] = []
        for token in plus.split(raw) {
            // A lower-case word beside a formula is prose: "Fe2O3 aus" is not Fe2O3 + Au + S.
            let words = token.split(whereSeparator: \.isWhitespace).map(String.init)
            let formula = words.count > 1 ? words.filter { !isProse($0) }.joined(separator: " ") : token
            let cleaned = leadingCoefficient
                .replacing(in: ChemistryMath.strippingState(formula)) { _ in "" }
                .trimmed
            if cleaned.isEmpty { continue }

            // The whole term first, then each word in it, for prose that is not Latin lower case.
            let candidates = [cleaned] + cleaned.split { $0 == " " || $0 == ":" }.map(String.init)
            var parsed: Species?
            for candidate in candidates {
                guard let counts = ChemistryMath.elementCounts(candidate, isKnown: isKnown) else { continue }
                parsed = Species(formula: candidate, counts: counts)
                break
            }
            guard let parsed else {
                if species.isEmpty { continue }
                return nil
            }
            species.append(parsed)
            if species.count > parseCeiling { break }
        }
        return species
    }

    private static func isProse(_ word: String) -> Bool {
        word.unicodeScalars.allSatisfy { $0.properties.generalCategory == .lowercaseLetter }
    }

    /// The smallest whole coefficients that balance the equation.
    ///
    /// One row per element and one column per species, reactants positive and products negative, so a
    /// balance is a positive vector in the null space.
    public static func balance(reactants: [Species], products: [Species]) -> Result<Balanced, Failure> {
        guard !reactants.isEmpty, !products.isEmpty else { return .failure(.noSolution) }
        guard reactants.count + products.count <= maxSpecies else { return .failure(.tooLarge) }

        let species = reactants + products
        var symbols: [String] = []
        for symbol in species.flatMap(\.counts.symbols) where !symbols.contains(symbol) { symbols.append(symbol) }

        for symbol in symbols {
            let onLeft = reactants.contains { $0.counts[symbol] != nil }
            let onRight = products.contains { $0.counts[symbol] != nil }
            if !onLeft || !onRight { return .failure(.oneSidedElement(symbol)) }
        }

        var matrix: [[Fraction]] = []
        for symbol in symbols {
            var row: [Fraction] = []
            for (column, item) in species.enumerated() {
                let count = Int64(item.counts[symbol] ?? 0)
                guard let value = Fraction(column < reactants.count ? count : -count) else { return .failure(.tooLarge) }
                row.append(value)
            }
            matrix.append(row)
        }

        guard let pivots = reduce(&matrix) else { return .failure(.tooLarge) }
        let free = species.indices.filter { !pivots.contains($0) }
        guard let freeColumn = free.first else { return .failure(.noSolution) }
        guard free.count == 1 else { return .failure(.underdetermined) }

        // Each pivot row now reads x_pivot + value * x_free = 0.
        var solution = [Fraction](repeating: .zero, count: species.count)
        solution[freeColumn] = .one
        for (row, column) in pivots.enumerated() { solution[column] = matrix[row][freeColumn].negated }

        guard let integers = smallestIntegers(solution) else { return .failure(.tooLarge) }
        guard integers.allSatisfy({ $0 > 0 }) else { return .failure(.noSolution) }
        guard integers.allSatisfy({ $0 <= maxCoefficient }) else { return .failure(.tooLarge) }
        let coefficients = integers.map { Int($0) }

        // The answer is checked against the input before it is believed.
        var tally: [Tally] = []
        for symbol in symbols {
            var sides = (left: 0, right: 0)
            for (index, item) in species.enumerated() {
                guard let atoms = multiply(item.counts[symbol] ?? 0, coefficients[index]) else { return .failure(.tooLarge) }
                let sum = (index < reactants.count ? sides.left : sides.right).addingReportingOverflow(atoms)
                if sum.overflow { return .failure(.tooLarge) }
                if index < reactants.count { sides.left = sum.partialValue } else { sides.right = sum.partialValue }
            }
            guard sides.left == sides.right else { return .failure(.noSolution) }
            tally.append(Tally(symbol: symbol, left: sides.left, right: sides.right))
        }

        let terms = zip(coefficients, species).map { Term(coefficient: $0, formula: $1.formula) }
        return .success(Balanced(
            reactants: Array(terms.prefix(reactants.count)),
            products: Array(terms.dropFirst(reactants.count)),
            tally: tally
        ))
    }

    /// Reduced row echelon form in place. Returns each row's pivot column, or nil on overflow.
    private static func reduce(_ matrix: inout [[Fraction]]) -> [Int]? {
        var pivots: [Int] = []
        for column in matrix[0].indices {
            let row = pivots.count
            guard row < matrix.count else { break }
            guard let pivotRow = (row..<matrix.count).first(where: { !matrix[$0][column].isZero }) else { continue }
            matrix.swapAt(row, pivotRow)

            let pivot = matrix[row][column]
            for c in matrix[row].indices {
                guard let value = matrix[row][c].divided(by: pivot) else { return nil }
                matrix[row][c] = value
            }
            for other in matrix.indices where other != row && !matrix[other][column].isZero {
                let factor = matrix[other][column]
                for c in matrix[other].indices {
                    guard let product = matrix[row][c].multiplied(by: factor),
                          let value = matrix[other][c].subtracting(product) else { return nil }
                    matrix[other][c] = value
                }
            }
            pivots.append(column)
        }
        return pivots
    }

    private static func smallestIntegers(_ solution: [Fraction]) -> [Int64]? {
        var multiple: Int64 = 1
        for value in solution {
            guard let next = Fraction.lcm(multiple, value.denominator) else { return nil }
            multiple = next
        }
        var scaled: [Int64] = []
        for value in solution {
            guard let whole = multiply(value.numerator, multiple / value.denominator) else { return nil }
            scaled.append(whole)
        }
        let divisor = scaled.reduce(0, Fraction.gcd)
        return divisor == 0 ? nil : scaled.map { $0 / divisor }
    }
}
