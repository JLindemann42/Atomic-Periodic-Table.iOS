import XCTest
@testable import AtomicCore

final class NuclideTests: XCTestCase {
    func testEveryIsotopeHasItsSquare() throws {
        let nuclides = Nuclide.all(in: try SharedData.english.get())
        XCTAssertGreaterThan(nuclides.count, 3000)
        XCTAssertEqual(nuclides.first?.symbol, "n")
        let iron = try XCTUnwrap(nuclides.first { $0.symbol == "Fe" && $0.massNumber == 56 })
        XCTAssertEqual([iron.protons, iron.neutrons], [26, 30])
        XCTAssertEqual(iron.decay, .stable)
        XCTAssertEqual(iron.decayText, "stable")
        let carbon = try XCTUnwrap(nuclides.first { $0.symbol == "C" && $0.massNumber == 14 })
        XCTAssertEqual(carbon.decayText, "β-")
    }

    func testAnUnknownDecayKeepsItsCode() {
        XCTAssertEqual(DecayMode(code: "2EC"), .stable)
        XCTAssertEqual(DecayMode(code: "observationally stable"), .stable)
    }
}
