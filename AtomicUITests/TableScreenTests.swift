#if os(iOS)
import XCTest

/// The tables, their search and their order.
@MainActor
final class TableScreenTests: ScreenTestCase {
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

    func testNuclidesAndSpectra() {
        launch(settings: ["debug_tier": "pro", "theme": "dark"])
        openTab(.tables)
        openEntry("table_nuclide")
        Thread.sleep(forTimeInterval: 3)
        keepScreenshot("table-nuclides")
        app.swipeUp()
        app.swipeLeft()
        keepScreenshot("table-nuclides-scrolled")
        goBack()
        openEntry("emission_title")
        expect("Hydrogen")
        Thread.sleep(forTimeInterval: 3)
        keepScreenshot("table-emission")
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

    func testFilterOfATable() {
        launch(settings: ["debug_tier": "pro"])
        openTab(.tables)
        openEntry("table_equations")
        let chip = app.buttons["Mechanics"].firstMatch
        XCTAssertTrue(chip.waitForExistence(timeout: 20))
        XCTAssertGreaterThan(chip.frame.minY, app.navigationBars.firstMatch.frame.maxY - 1, "The chips are under the title")
        tap(chip)
        XCTAssertTrue(chip.isSelected)
        keepScreenshot("table-filter")
    }

    func testOrderAndLockedTable() {
        launch()
        openTab(.tables)
        tap(app.buttons["Change Order"])
        keepScreenshot("tables-order")
        app.buttons["Change Order"].tap()
        openEntry("table_poisson")
        expect("More data for every element")
        goBack()
        XCTAssertTrue(app.buttons["Poisson's ratio"].firstMatch.exists || element(containing: "Poisson").exists)
    }
}
#endif
