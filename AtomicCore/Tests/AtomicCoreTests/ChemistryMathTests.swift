import XCTest
@testable import AtomicCore

/// Port of Android's `ChemistryMathTest.kt`.
final class ChemistryMathTests: XCTestCase {
    private let masses = [
        "H": 1.008, "C": 12.011, "N": 14.007, "O": 15.999, "Na": 22.990, "S": 32.06, "Cl": 35.45, "K": 39.098,
        "Ca": 40.078, "Fe": 55.845, "Cu": 63.546, "Zn": 65.38,
    ]

    private func parse(_ formula: String) -> FormulaResult? {
        ChemistryMath.parseFormula(formula) { masses[$0] }
    }

    private func counts(_ formula: String) -> [String: Int]? {
        ChemistryMath.elementCounts(formula) { masses[$0] != nil }?.byElement
    }

    private func assertMass(_ formula: String, _ mass: Double, accuracy: Double = 0.02, line: UInt = #line) throws {
        XCTAssertEqual(try XCTUnwrap(parse(formula), formula, line: line).molarMass, mass, accuracy: accuracy, line: line)
    }

    func testSimpleFormulas() throws {
        try assertMass("H2O", 18.015)
        try assertMass("H2SO4", 98.07)
        try assertMass("NaCl", 58.44)
        try assertMass("CO2", 44.009)
        try assertMass("C6H12O6", 180.156)
    }

    func testGroups() throws {
        try assertMass("Ca(OH)2", 74.092)
        XCTAssertEqual(counts("Fe2(SO4)3"), ["Fe": 2, "S": 3, "O": 12])
        XCTAssertNil(parse("Ca(OH2"))
        XCTAssertNil(parse("CaOH)2"))
        XCTAssertNil(parse("()2"))
    }

    /// Android refuses a formula that starts with a group. See docs/porting-notes.md, D2.
    func testFormulaStartingWithAGroup() {
        XCTAssertEqual(counts("(NH4)2SO4"), ["N": 2, "H": 8, "S": 1, "O": 4])
    }

    func testSubscriptsAndLowerCase() throws {
        XCTAssertEqual(parse("H₂SO₄"), parse("H2SO4"))
        XCTAssertEqual(parse("h2so4"), parse("H2SO4"))
        XCTAssertEqual(parse("h2so4")?.formula, "H2SO4")
    }

    func testPercentagesSumToOneHundred() throws {
        let water = try XCTUnwrap(parse("H2O"))
        XCTAssertEqual(water.parts.reduce(0) { $0 + $1.percent }, 100, accuracy: 0.001)
        XCTAssertEqual(water.parts[0].percent, 11.19, accuracy: 0.05)
        XCTAssertEqual(water.parts.map(\.symbol), ["H", "O"])
    }

    func testRepeatedElementsAreCombined() {
        XCTAssertEqual(counts("CH3COOH"), ["C": 2, "H": 4, "O": 2])
    }

    func testOrdinaryWordsAreNotFormulas() {
        for word in ["percentage", "composition", "since", "notice", "brass", "conscious", "", "hello world", "Xx2"] {
            XCTAssertNil(parse(word), word)
            XCTAssertNil(counts(word), word)
        }
    }

    func testStateIsDroppedButStructureIsNot() {
        XCTAssertEqual(counts("H2O(l)"), ["H": 2, "O": 1])
        XCTAssertEqual(counts("O2 (g)"), ["O": 2])
        XCTAssertEqual(counts("NaCl(aq)"), ["Na": 1, "Cl": 1])
        XCTAssertEqual(counts("Ca(OH)2"), ["Ca": 1, "O": 2, "H": 2])
    }

    func testHydrates() throws {
        XCTAssertEqual(counts("CuSO4·5H2O"), ["Cu": 1, "S": 1, "O": 9, "H": 10])
        XCTAssertEqual(counts("CuSO4*5H2O"), counts("CuSO4·5H2O"))
        XCTAssertEqual(counts("Na2CO3·H2O"), ["Na": 2, "C": 1, "O": 4, "H": 2])
        try assertMass("CuSO4·5H2O", 249.68, accuracy: 0.05)
        try assertMass("cuso4·5h2o", 249.68, accuracy: 0.05)
        XCTAssertNil(counts("CuSO4·"))
        XCTAssertNil(counts("CuSO4·5"))
    }

    /// Swift traps on overflow where Kotlin wraps, so a silly formula must be refused, not crash the app.
    func testNumbersThatDoNotFit() {
        XCTAssertNil(parse("(((H999999999)999999999)999999999)999999999"))
        XCTAssertNotNil(parse("H99999999999999999999"))
    }

    func testNeutronsAndMoles() throws {
        XCTAssertEqual(ChemistryMath.neutrons(massNumber: 238, atomicNumber: 92), 146)
        XCTAssertEqual(ChemistryMath.neutrons(massNumber: 1, atomicNumber: 1), 0)
        XCTAssertNil(ChemistryMath.neutrons(massNumber: 1, atomicNumber: 6))
        XCTAssertEqual(ChemistryMath.moles(ofParticles: ChemistryMath.particles(inMoles: 2)), 2, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(ChemistryMath.moles(grams: 9, molarMass: 18)), 0.5, accuracy: 1e-9)
        XCTAssertNil(ChemistryMath.moles(grams: 9, molarMass: 0))
    }

    func testAverageAtomicMass() throws {
        let percent = try XCTUnwrap(ChemistryMath.averageAtomicMass([(34.969, 75.76), (36.966, 24.24)]))
        let fraction = try XCTUnwrap(ChemistryMath.averageAtomicMass([(34.969, 0.7576), (36.966, 0.2424)]))
        XCTAssertEqual(percent, 35.45, accuracy: 0.01)
        XCTAssertEqual(fraction, percent, accuracy: 1e-9)
        XCTAssertNil(ChemistryMath.averageAtomicMass([]))
    }
}
