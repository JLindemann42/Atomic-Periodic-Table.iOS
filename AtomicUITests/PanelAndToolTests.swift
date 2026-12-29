#if os(iOS)
import XCTest

/// What slides up over the tables, and the tools.
@MainActor
final class PanelAndToolTests: ScreenTestCase {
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

    /// What is saved in a tool is there when it is opened again, and fills it in.
    func testSavedResults() {
        launch(settings: ["debug_tier": "pro"])
        openTab(.tools)
        save("calculator_title", ["H2SO4\n"], row: "H2SO4", restores: "H2SO4")
        save("unit_title", [], row: "1 ", restores: "1")
        save("balancer_tool_title", ["Fe + O2 -> Fe2O3\n"], row: "4Fe + 3O₂ → 2Fe₂O₃", restores: "Fe + O2 -> Fe2O3")
        save("ideal_gas_calculator_title", ["1", "2", "100\n"], row: "16.411", restores: "1")
    }

    private func save(_ tool: String, _ fields: [String], row: String, restores text: String) {
        openEntry(tool)
        for (index, field) in fields.enumerated() { type(field, field: index) }
        tap(app.buttons["Add to Favorites"])
        goBack()
        openEntry(tool)
        let saved = button(startingWith: row)
        XCTAssertTrue(saved.waitForExistence(timeout: 10), "\(row) is not saved")
        scroll(to: saved)
        saved.tap()
        XCTAssertEqual(app.textFields.firstMatch.value as? String, text)
        XCTAssertTrue(app.buttons["Add to Favorites"].isSelected, "\(tool) does not know that it is saved")
        keepScreenshot("saved-\(tool)")
        goBack()
    }

    private func type(_ text: String, field index: Int) {
        let field = app.textFields.element(boundBy: index)
        tap(field)
        field.typeText(text)
    }
}
#endif
