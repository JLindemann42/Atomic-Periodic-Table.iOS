import XCTest

/// The tables and the tools.
@MainActor
final class ReferenceScreenTests: ScreenTestCase {
    func testTables() {
        launch(settings: ["debug_tier": "pro"])
        openTab(.tables)
        expect("Isotopes")
        keepScreenshot("tables")
        let tables = [
            ("isotopes_title", "Hydrogen"), ("table_ph", "Bromothymol Blue"), ("table_electrochemical", "Lithium"),
            ("table_equations", "Density"), ("table_ionization", "Hydrogen"), ("table_solubility", "SO₄²⁻"),
            ("table_poisson", "Andesite"), ("constants_tite", "Pi (π)"), ("table_geology", "Plagioclase"),
            ("table_alloy", "Stainless steel"),
        ]
        for (key, content) in tables {
            openEntry(key)
            expect(content)
            keepScreenshot("table-\(key)")
            goBack()
        }
    }

    func testPanelsOfTheTables() {
        launch(settings: ["debug_tier": "pro"])
        openTab(.tables)
        let panels = [
            ("isotopes_title", "Helium", "He-4"), ("table_ionization", "Lithium", "75.6"),
            ("table_equations", "Density", "Density"), ("table_poisson", "Andesite", "0.5"),
            ("table_geology", "Plagioclase", "Hardness"), ("table_alloy", "Stainless steel", "Open base element"),
        ]
        for (key, row, content) in panels {
            openEntry(key)
            tap(button(startingWith: row))
            expect(content)
            keepScreenshot("panel-\(key)")
            if key == "table_alloy" {
                tap(app.buttons["Open base element"])
                XCTAssertTrue(app.navigationBars["Iron"].waitForExistence(timeout: 10))
            } else {
                closePanel()
                goBack()
            }
        }
    }

    func testSearchInATable() {
        launch()
        openTab(.tables)
        openEntry("table_equations")
        tap(app.navigationBars.buttons.matching(NSPredicate(format: "label CONTAINS 'earch'")).firstMatch)
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.typeText("Density")
        expect("Density")
        keepScreenshot("table-search")
    }

    func testOrderAndLockedTable() {
        launch()
        openTab(.tables)
        tap(app.buttons["Change Order"])
        keepScreenshot("tables-order")
        app.buttons["Change Order"].tap()
        openEntry("table_poisson")
        expect("PRO cannot be bought")
        goBack()
        XCTAssertTrue(app.buttons["Poisson's ratio"].firstMatch.exists || element(containing: "Poisson").exists)
    }

    func testTools() {
        launch(settings: ["debug_tier": "pro"])
        openTab(.tools)
        expect("Equation Balancer")
        keepScreenshot("tools")

        openEntry("calculator_title")
        type("H2SO4\n", field: 0)
        expect("98.0")
        tap(app.buttons["Add to Favorites"])
        keepScreenshot("tool-molar-mass")
        goBack()

        openEntry("unit_title")
        expect("0.001")
        keepScreenshot("tool-units")
        goBack()

        openEntry("balancer_tool_title")
        type("Fe + O2 -> Fe2O3\n", field: 0)
        expect("4 Fe + 3 O₂ → 2 Fe₂O₃")
        keepScreenshot("tool-balancer")
        goBack()

        openEntry("ideal_gas_calculator_title")
        type("1", field: 0)
        type("1", field: 1)
        type("100\n", field: 2)
        expect("8.2057")
        keepScreenshot("tool-ideal-gas")
        goBack()

        openEntry("dictionary")
        expect("Density")
        keepScreenshot("tool-dictionary")
    }

    private func type(_ text: String, field index: Int) {
        let field = app.textFields.element(boundBy: index)
        tap(field)
        field.typeText(text)
    }
}
