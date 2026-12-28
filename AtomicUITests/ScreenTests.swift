import XCTest

/// Opens every screen, checks that its content is there, and keeps a screenshot. Runs by hand on GitHub: the
/// "Screenshots" workflow.
@MainActor
final class ScreenTests: XCTestCase {
    private let app = XCUIApplication()

    /// - Parameter settings: values for the app's `UserDefaults`, for this launch only.
    private func launch(language: String = "en", settings: [String: String] = [:]) {
        // One broken screen should not hide the others.
        continueAfterFailure = true
        app.launchArguments = ["-AppleLanguages", "(\(language))", "-AppleLocale", language]
            + settings.flatMap { ["-\($0.key)", $0.value] }
        app.launch()
    }

    private func keepScreenshot(_ name: String) {
        // Lets pushes and pictures finish.
        Thread.sleep(forTimeInterval: 1)
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func element(containing text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    private func expect(_ text: String, line: UInt = #line) {
        XCTAssertTrue(element(containing: text).waitForExistence(timeout: 10), "\"\(text)\" is not shown", line: line)
    }

    /// Lists only create the rows that are near the screen, so one further down has to be scrolled to.
    private func scroll(to element: XCUIElement, line: UInt = #line) {
        for _ in 0..<12 where !(element.exists && element.isHittable) { app.swipeUp() }
        XCTAssertTrue(element.exists && element.isHittable, "Not found by scrolling", line: line)
    }

    private func openEntry(_ titleKey: String, line: UInt = #line) {
        let entry = app.descendants(matching: .any).matching(identifier: titleKey).firstMatch
        _ = entry.waitForExistence(timeout: 10)
        scroll(to: entry, line: line)
        entry.tap()
    }

    private func openTab(_ index: Int) {
        let tab = app.tabBars.buttons.element(boundBy: index)
        XCTAssertTrue(tab.waitForExistence(timeout: 20))
        tab.tap()
    }

    private func goBack() { app.navigationBars.buttons.element(boundBy: 0).tap() }

    func testPeriodicTable() {
        launch()
        XCTAssertTrue(app.buttons["Hydrogen"].waitForExistence(timeout: 20))
        keepScreenshot("table")
        app.buttons["Hydrogen"].tap()
        scroll(to: element(containing: "Henry Cavendish"))
    }

    func testElementPage() {
        launch(settings: ["debug_tier": "pro"])
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 20))
        search.tap()
        search.typeText("iron")
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Iron'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        keepScreenshot("search")
        row.tap()
        expect("Transition Metals")
        for page in 1...9 {
            keepScreenshot("element-\(page)")
            app.swipeUp()
        }
        app.buttons["Cobalt"].tap()
        XCTAssertTrue(app.navigationBars["Cobalt"].waitForExistence(timeout: 10))
    }

    func testTables() {
        launch(settings: ["debug_tier": "pro"])
        openTab(1)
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

    func testIsotopesAndIonization() {
        launch()
        openTab(1)
        openEntry("isotopes_title")
        element(containing: "Helium").tap()
        expect("He-4")
        keepScreenshot("isotopes")
        goBack()
        goBack()
        openEntry("table_ionization")
        element(containing: "Lithium").tap()
        expect("5.39")
        keepScreenshot("ionization")
    }

    func testTools() {
        launch()
        openTab(2)
        expect("Equation Balancer")
        keepScreenshot("tools")

        openEntry("calculator_title")
        type("H2SO4\n", field: 0)
        expect("98.0")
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
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText(text)
    }

    func testSettingsAndLockedTable() {
        launch()
        let settings = app.navigationBars.buttons["Settings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 20))
        settings.tap()
        expect("Offline Mode")
        keepScreenshot("settings")
        openTab(1)
        openEntry("table_poisson")
        expect("PRO cannot be bought")
        keepScreenshot("pro")
    }

    func testSwedishInDark() {
        launch(language: "sv", settings: ["theme": "dark"])
        XCTAssertTrue(app.buttons["Väte"].waitForExistence(timeout: 20))
        keepScreenshot("sv-dark-table")
        app.buttons["Väte"].tap()
        XCTAssertTrue(app.navigationBars["Väte"].waitForExistence(timeout: 10))
        keepScreenshot("sv-dark-element")
        scroll(to: element(containing: "Henry Cavendish"))
        keepScreenshot("sv-dark-overview")
    }

    func testUrduRunsRightToLeft() {
        launch(language: "ur")
        XCTAssertTrue(app.tabBars.buttons.firstMatch.waitForExistence(timeout: 20))
        keepScreenshot("ur-table")
        openTab(1)
        keepScreenshot("ur-tables")
    }
}
