import XCTest
@testable import AtomicCore

final class ElementTests: XCTestCase {
    private func element(_ key: String) throws -> Element {
        try XCTUnwrap(SharedData.english.get().element(key: key), key)
    }

    func testEveryLanguageHasEveryElement() throws {
        for language in SharedData.languages {
            let table = try SharedData.table(language)
            XCTAssertEqual(table.elements.map(\.number), Array(1...118), language)
            XCTAssertTrue(table.elements.allSatisfy { !$0.name.isEmpty }, language)
            // The data has no isotopes from bohrium on.
            XCTAssertEqual(table.elements.filter { $0.isotopes.isEmpty && $0.number < 107 }.map(\.key), [], language)
        }
    }

    func testIron() throws {
        let iron = try element("iron")
        XCTAssertEqual(iron.symbol, "Fe")
        XCTAssertEqual(iron.number, 26)
        XCTAssertEqual(try XCTUnwrap(iron.atomicMass), 55.845, accuracy: 1e-9)
        XCTAssertEqual(iron.shells, [2, 8, 14, 2])
        XCTAssertEqual(iron.ionizationEnergies.count, 26)
        XCTAssertEqual(iron.ionizationEnergies.first, "7.9024 (eV)")
        XCTAssertEqual(iron.oxidationStates, [-4, -2, -1, 0, 1, 2, 3, 4, 5, 6, 7])
        XCTAssertEqual(iron.point(.melting, in: .celsius), "1538 (°C)")
        XCTAssertNil(iron[.vanDerWaalsRadius], "\"--- (pm)\" is not a figure")
        XCTAssertNil(iron[.superconductingPoint])
        let hazard = Hazard(iron)
        XCTAssertEqual([hazard.health, hazard.flammability, hazard.instability], [1, 1, 0])
        XCTAssertNil(hazard.special)
    }

    func testIsotopes() throws {
        let iron = try element("iron")
        let fe56 = try XCTUnwrap(iron.isotopes.first { $0.name == "Fe-56" })
        XCTAssertEqual(fe56.massNumber, 56)
        XCTAssertEqual(fe56.neutrons, "30")
        XCTAssertTrue(fe56.isStable)
        XCTAssertFalse(try XCTUnwrap(iron.isotopes.first { $0.name == "Fe-55" }).isStable)
    }

    func testEveryElementHasAMassAndShells() throws {
        for element in try SharedData.english.get().elements {
            XCTAssertNotNil(element.atomicMass, element.key)
            XCTAssertEqual(element.shells.reduce(0, +), element.number, element.key)
        }
    }

    func testAbundance() throws {
        let iron = try element("iron")
        XCTAssertEqual(Abundance.earthCrust.value(in: iron), .bare("46,500"))
        XCTAssertEqual(Abundance.sun.value(in: iron), .bare("9.0 × 10⁵"))
        XCTAssertEqual(Abundance.seaWater.unitKey, "ai_unit_ug_per_l")
        let argon = try element("argon")
        XCTAssertEqual(Abundance.meteorites.value(in: argon), .trace)
        XCTAssertEqual(Abundance.crustalRocks.value(in: argon), .missing, "a JSON null")
        for element in try SharedData.english.get().elements {
            for place in Abundance.allCases {
                if case .complete(let text) = place.value(in: element) {
                    XCTAssertTrue(text.contains("%") || text.contains("mg/kg"), "\(element.key) \(place): \(text)")
                }
            }
        }
    }

    func testFormat() {
        XCTAssertEqual(ElementFormat.superscripted("3d^10 4s^2"), "3d¹⁰ 4s²")
        XCTAssertEqual(ElementFormat.superscripted("Fe^2+, Fe^3+"), "Fe²⁺, Fe³⁺")
        XCTAssertEqual(ElementFormat.superscripted("Cl^-"), "Cl⁻")
        XCTAssertEqual(ElementFormat.superscripted("4×10^−20 (cm^3)"), "4×10⁻²⁰ (cm³)")
        XCTAssertEqual(ElementFormat.subscripted(formula: "Fe2(SO4)3"), "Fe₂(SO₄)₃")
        XCTAssertEqual(ElementFormat.subscripted(formula: "2C6H12"), "2C₆H₁₂")
    }

    func testDisplayModes() throws {
        let iron = try element("iron")
        func text(_ id: String, _ unit: TemperatureUnit = .kelvin) throws -> String? {
            try XCTUnwrap(TableDisplayMode.all.first { $0.id == id }).text(for: iron, temperature: unit)
        }
        XCTAssertEqual(try text("name"), "Iron")
        XCTAssertEqual(try text("boiling_point", .celsius), "2861 °C")
        XCTAssertEqual(try text("specific_heat"), "0.449 J/(g·K)")
        XCTAssertNil(try text("superconducting_point"))
        XCTAssertEqual(Set(TableDisplayMode.all.map(\.id)).count, TableDisplayMode.all.count)
        XCTAssertEqual(TableDisplayMode.electronegativityColour(for: iron), 0xFF7A00) // 225 / 1.83
        XCTAssertNil(TableDisplayMode.electronegativityColour(for: try element("helium")))
    }

    func testLayout() {
        let cells = (1...118).compactMap(PeriodicTableLayout.cell)
        XCTAssertEqual(Set(cells).count, 118, "no two elements share a tile")
        XCTAssertTrue(cells.allSatisfy { (0..<18).contains($0.column) && (0..<10).contains($0.row) })
        XCTAssertFalse(cells.contains(PeriodicTableLayout.lanthanoidPlaceholder))
        XCTAssertFalse(cells.contains(PeriodicTableLayout.actinoidPlaceholder))
        // Copper, silver, gold and roentgenium are all in group 11.
        XCTAssertEqual([29, 47, 79, 111].compactMap { PeriodicTableLayout.cell(number: $0)?.column }, [10, 10, 10, 10])
        XCTAssertNil(PeriodicTableLayout.cell(number: 119))
    }

    func testSearch() throws {
        let swedish = try SharedData.table("sv")
        XCTAssertEqual(swedish.search("jarn").first?.key, "iron")
        XCTAssertEqual(swedish.search("iron").first?.key, "iron")
        let english = try SharedData.english.get()
        XCTAssertEqual(english.search("Fe").first?.key, "iron")
        XCTAssertEqual(english.search("26").map(\.key), ["iron"])
        XCTAssertEqual(english.search(" ").count, 118)
        XCTAssertTrue(english.search("zzz").isEmpty)
    }

    func testRealMassesWeighAFormula() throws {
        let table = try SharedData.english.get()
        let acid = try XCTUnwrap(ChemistryMath.parseFormula("H2SO4") { table.element(symbol: $0)?.atomicMass })
        XCTAssertEqual(acid.molarMass, 98.07, accuracy: 0.05)
    }
}
