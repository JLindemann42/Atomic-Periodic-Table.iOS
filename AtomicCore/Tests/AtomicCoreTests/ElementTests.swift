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

    func testUsesAndSources() throws {
        let aluminium = try element("aluminium")
        XCTAssertEqual(aluminium[.mainSource], "Bauxite")
        XCTAssertEqual(aluminium.topProducer, "China (2025)")
        let oganesson = try element("oganesson")
        XCTAssertNil(oganesson[.mainUses])
        XCTAssertNil(oganesson.topProducer, "a year alone says nothing")
        for language in SharedData.languages {
            for element in try SharedData.table(language).elements {
                for property in [ElementProperty.mainUses, .mainSource, .productionMethod, .topProducer, .topProducerYear, .biologicalRole] {
                    XCTAssertNotNil(element.fields[property.rawValue], "\(language) \(element.key) \(property)")
                }
                XCTAssertNotNil(element[.biologicalRole], "\(language) \(element.key)")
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

    /// The same cases as the other platforms' tests of their `FormulaText`.
    func testFormulas() {
        for (plain, printed) in [
            ("H2SO4", "H₂SO₄"), ("Fe2(SO4)3", "Fe₂(SO₄)₃"), ("C12H22O11", "C₁₂H₂₂O₁₁"), ("K4[Fe(CN)6]", "K₄[Fe(CN)₆]"),
            ("CuSO4·5H2O", "CuSO₄·5H₂O"), ("4Fe + 3O2 → 2Fe2O3", "4Fe + 3O₂ → 2Fe₂O₃"), ("SO4^2-", "SO₄²⁻"), ("NH4^+", "NH₄⁺"),
            ("Topaz (Al2(F,OH)2SiO4)", "Topaz (Al₂(F,OH)₂SiO₄)"), ("Gypsum (CaSO4 2H2O)", "Gypsum (CaSO₄ 2H₂O)"),
            ("NaCl", "NaCl"), ("", ""),
        ] {
            XCTAssertEqual(ElementFormat.formula(plain), printed)
        }
        for (plain, printed) in [
            ("The molar mass of **H2SO4** is 98.08 g/mol.", "The molar mass of **H₂SO₄** is 98.08 g/mol."),
            ("M(Ca(OH)2) = 74.09 g/mol", "M(Ca(OH)₂) = 74.09 g/mol"), ("4Fe + 3O2 → 2Fe2O3", "4Fe + 3O₂ → 2Fe₂O₃"),
            ("(NH4)2SO4, O2 and O3", "(NH₄)₂SO₄, O₂ and O₃"), ("Quartz (SiO2)", "Quartz (SiO₂)"),
            ("SO4^2- and Fe^3+", "SO₄²⁻ and Fe³⁺"), ("4f^14 6s^2", "4f¹⁴ 6s²"),
        ] {
            XCTAssertEqual(ElementFormat.formulas(in: plain), printed)
        }
        for text in [
            "K2 L8 M18 N2", "K2 L8 M18 N18 O2 P0", "U235 and C14", "vitamin B12", "P6_3/mmc", "Fm-3m", "Zn2+", "SO42-", "pH7.4",
            "UN1049", "https://example.com/H2O", "?formula=H2O", "Element 26, 2024", "H₂O",
        ] {
            XCTAssertEqual(ElementFormat.formulas(in: text), text)
        }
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
