import XCTest
@testable import AtomicCore

final class ReferenceTests: XCTestCase {
    private let reference = Reference.shared

    func testNoTableIsEmpty() {
        XCTAssertEqual(reference.constants.count, 58)
        XCTAssertEqual(reference.equations.count, 77)
        XCTAssertEqual(reference.indicators.count, 4)
        XCTAssertEqual(reference.poisson.count, 52)
        XCTAssertEqual(reference.geology.count, 25)
        XCTAssertEqual(reference.dictionary.count, 151)
        XCTAssertEqual(reference.series.count, 33)
        XCTAssertEqual(reference.alloys.count, 15)
    }

    func testCatalanIsNotEuler() throws {
        let catalan = try XCTUnwrap(reference.constants.first { $0.name == "Catalan constant" })
        XCTAssertTrue(catalan.value.hasPrefix("0.9159655941"), catalan.value)
    }

    func testElementsExist() throws {
        let table = try SharedData.english.get()
        for electrode in reference.series {
            XCTAssertEqual(table.element(key: electrode.element)?.symbol, electrode.symbol, electrode.element)
        }
        for alloy in reference.alloys { XCTAssertNotNil(table.element(key: alloy.base), alloy.name) }
    }

    func testSeriesIsSorted() {
        XCTAssertEqual(reference.series.map(\.voltage), reference.series.map(\.voltage).sorted())
    }

    /// Against the file Android generates, which the Windows app is checked against too.
    func testSolubilityMatchesTheGoldenFile() throws {
        let golden = try XCTUnwrap(String(data: SharedData.file("golden/solubility.tsv"), encoding: .utf8))
            .split(whereSeparator: \.isNewline)
            .filter { !$0.hasPrefix("#") }
            .map { $0.split(separator: "\t", omittingEmptySubsequences: false).map(String.init) }
        XCTAssertEqual(Array(try XCTUnwrap(golden.first).dropFirst()), reference.solubility.anions)
        XCTAssertEqual(
            golden.dropFirst().map { $0 },
            reference.solubility.rows.map { [$0.cation] + $0.values.map(\.rawValue) }
        )
    }
}
