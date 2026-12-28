import XCTest
@testable import AtomicCore

/// Port of Android's `EquationBalancerTest.kt`.
final class EquationBalancerTests: XCTestCase {
    private let known: Set<String> = [
        "H", "C", "N", "O", "Na", "Mg", "Al", "S", "Cl", "K", "Ca", "Fe", "Cu", "Zn", "Mn", "P", "U",
    ]

    private func parse(_ equation: String) -> EquationBalancer.Parsed {
        EquationBalancer.parse(equation) { known.contains($0) }
    }

    /// Nil when the text is not an equation.
    private func balance(_ equation: String) -> Result<EquationBalancer.Balanced, EquationBalancer.Failure>? {
        guard case let .sides(reactants, products) = parse(equation) else { return nil }
        return EquationBalancer.balance(reactants: reactants, products: products)
    }

    private func coefficients(_ equation: String) throws -> [Int] {
        let balanced = try XCTUnwrap(balance(equation), equation).get()
        return (balanced.reactants + balanced.products).map(\.coefficient)
    }

    private func failure(_ equation: String) -> EquationBalancer.Failure? {
        guard case let .failure(reason)? = balance(equation) else { return nil }
        return reason
    }

    func testTextbookEquations() throws {
        XCTAssertEqual(try coefficients("Fe + O2 -> Fe2O3"), [4, 3, 2])
        XCTAssertEqual(try coefficients("H2 + O2 -> H2O"), [2, 1, 2])
        XCTAssertEqual(try coefficients("Fe + O2 -> Fe3O4"), [3, 2, 1])
        XCTAssertEqual(try coefficients("C3H8 + O2 -> CO2 + H2O"), [1, 5, 3, 4])
        XCTAssertEqual(try coefficients("Ca(OH)2 + H3PO4 -> Ca3(PO4)2 + H2O"), [3, 2, 1, 6])
        XCTAssertEqual(try coefficients("(NH4)2SO4 + NaOH -> Na2SO4 + NH3 + H2O"), [1, 2, 1, 2, 2])
    }

    /// Floating point leaves residues here on rows that must be exactly zero.
    func testSixSpeciesRedox() throws {
        XCTAssertEqual(try coefficients("KMnO4 + HCl -> KCl + MnCl2 + H2O + Cl2"), [2, 16, 2, 2, 8, 5])
    }

    func testEveryArrow() throws {
        for arrow in ["->", "-->", "→", "=>", "=", "⇌", "<->"] {
            XCTAssertEqual(try coefficients("H2 + O2 \(arrow) H2O"), [2, 1, 2], arrow)
        }
        XCTAssertEqual(EquationBalancer.arrow.first(in: "H2 --> H2")?.groups[0], "-->")
        XCTAssertEqual(EquationBalancer.arrow.first(in: "H2 <-> H2")?.groups[0], "<->")
        XCTAssertEqual(EquationBalancer.arrow.first(in: "H2 = O2 -> H2O")?.groups[0], "=")
    }

    func testComparisonsAreNotEquations() {
        for text in ["density >= 5", "mass == 12", "H2 == H2", "a <= b", "a != b"] {
            XCTAssertEqual(parse(text), .noArrow, text)
        }
    }

    func testStatesAndSuppliedCoefficientsAreIgnored() throws {
        XCTAssertEqual(try coefficients("H2(g) + O2(g) -> H2O(l)"), [2, 1, 2])
        XCTAssertEqual(try coefficients("5H2 + 9O2 -> 3H2O"), [2, 1, 2])
    }

    func testAChargeIsNotASeparator() {
        guard case let .sides(reactants, _) = parse("Na+ + Cl -> NaCl") else { return XCTFail("not read") }
        XCTAssertEqual(reactants.count, 2)
    }

    func testProseAroundTheEquationIsDropped() throws {
        XCTAssertEqual(try coefficients("balance this reaction: Fe + O2 -> Fe2O3"), [4, 3, 2])
        XCTAssertEqual(try coefficients("Fe + O2 -> Fe2O3 aus"), [4, 3, 2])
    }

    func testFailuresAreToldApart() {
        XCTAssertEqual(failure("H2 + O2 -> H2"), .oneSidedElement("O"))
        XCTAssertEqual(failure("CO + O2 + H2 -> CO2 + H2O"), .underdetermined)
        XCTAssertEqual(parse("Fe + O2"), .noArrow)
        XCTAssertEqual(parse("gold is denser than lead"), .noArrow)
        XCTAssertEqual(parse("Xx -> Yy"), .notAnEquation)
        XCTAssertEqual(parse("Fe + O2 ->"), .notAnEquation)
        let side = Array(repeating: "H2", count: 8).joined(separator: " + ")
        XCTAssertEqual(parse("\(side) -> \(side)"), .tooManySpecies)
    }

    func testTheTallyProvesTheAnswer() throws {
        let balanced = try XCTUnwrap(balance("C3H8 + O2 -> CO2 + H2O")).get()
        XCTAssertEqual(balanced.tally.map(\.symbol), ["C", "H", "O"])
        XCTAssertEqual(balanced.tally.map(\.left), [3, 8, 10])
        XCTAssertEqual(balanced.tally.map(\.right), [3, 8, 10])
    }

    func testFractions() {
        XCTAssertEqual(Fraction(2, 4), Fraction(1, 2))
        XCTAssertEqual(Fraction(1, -2), Fraction(-1, 2))
        XCTAssertNil(Fraction(1, 0))
        XCTAssertNil(Fraction(.max)?.multiplied(by: Fraction(2)!))
        XCTAssertEqual(Fraction(1, 3)?.adding(Fraction(1, 6)!), Fraction(1, 2))
    }
}
