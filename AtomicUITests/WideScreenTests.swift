import XCTest

/// The screens that are laid out differently where there is room, on an iPad on its side and in the Mac's window.
@MainActor
final class WideScreenTests: ScreenTestCase {
    #if os(iOS)
    private let device = "ipad"
    #else
    private let device = "mac"
    #endif

    private func start(_ settings: [String: String] = [:], keepsDisplayMode: Bool = false) {
        #if os(iOS)
        XCUIDevice.shared.orientation = .landscapeLeft
        #endif
        launch(settings: settings, keepsDisplayMode: keepsDisplayMode)
        // The system opens the chat again if the test before this one left it open.
        let close = app.buttons["chat-close"].firstMatch
        if close.waitForExistence(timeout: 2) { press(close) }
    }

    private func keep(_ name: String) { keepScreenshot("\(device)-\(name)") }

    /// A tab on an iPad, whose names are the same as the sidebar's on a Mac.
    private func open(_ tab: String, _ sidebarID: String) {
        #if os(iOS)
        tap(app.buttons[tab].firstMatch)
        #else
        tap(app.descendants(matching: .any).matching(identifier: sidebarID).firstMatch)
        #endif
    }

    /// A table or a tool: one press on a Mac, and through its tab on an iPad.
    private func openPlace(_ id: String) {
        #if os(iOS)
        openEntry(id)
        #else
        let row = app.descendants(matching: .any).matching(identifier: id).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        // A row under the bar at the bottom counts as one that can be clicked.
        let bottom = app.buttons["ask-atomic"].firstMatch.frame.minY - 20
        for _ in 0..<8 where !row.isHittable || row.frame.maxY > bottom { app.outlines.firstMatch.scroll(byDeltaX: 0, deltaY: -150) }
        row.click()
        #endif
    }

    private func leaveEntry() {
        #if os(iOS)
        goBack()
        #endif
    }

    private func write(_ text: String) {
        let field = app.textFields.firstMatch
        tap(field)
        field.typeText(text)
    }

    func testHomeAndElement() {
        start(keepsDisplayMode: true)
        XCTAssertTrue(button(startingWith: "Oganesson").waitForExistence(timeout: 20))
        // The whole table is on screen, and on the Mac one element is in its gap.
        XCTAssertTrue(button(startingWith: "Hydrogen").isHittable)
        XCTAssertTrue(button(startingWith: "Lawrencium").isHittable)
        #if os(macOS)
        XCTAssertTrue(app.descendants(matching: .any)["spotlight"].firstMatch.exists)
        #else
        XCTAssertFalse(app.descendants(matching: .any)["spotlight"].firstMatch.exists)
        #endif
        keep("home")
        tap(app.buttons["Display Mode"].firstMatch)
        expect("Random Element")
        keep("display-mode")
        tap(button(startingWith: "Element Groups"))
        keep("home-groups")
        tap(button(startingWith: "Iron"))
        expect("Overview")
        expect("Temperatures")
        Thread.sleep(forTimeInterval: 4)
        keep("element")
        scrollDown()
        keep("element-scrolled")
        tap(app.buttons["Isotopes"].firstMatch)
        expect("Fe-")
        keep("isotopes")
    }

    func testUsesAndSources() {
        start(["card_order": "uses"])
        tap(button(startingWith: "Aluminium"))
        for text in ["Uses & Sources", "Aircraft parts", "Bauxite", "China (2025)", "No known biological role"] { expect(text) }
        keep("uses")
    }

    func testDark() {
        start(["theme": "dark"])
        XCTAssertTrue(button(startingWith: "Hydrogen").waitForExistence(timeout: 20))
        keep("home-dark")
        tap(button(startingWith: "Copper"))
        expect("Temperatures")
        Thread.sleep(forTimeInterval: 4)
        keep("element-dark")
    }

    func testTablesAndTools() {
        start(["debug_tier": "pro"])
        #if os(iOS)
        open("Tables", "")
        expect("Isotopes")
        keep("tables")
        #endif
        for (key, content) in [
            ("isotopes_title", "Hydrogen"), ("table_ph", "Bromothymol Blue"), ("table_equations", "Density"),
            ("table_nuclide", ""), ("table_alloy", "Stainless steel"),
        ] {
            openPlace(key)
            if content.isEmpty { Thread.sleep(forTimeInterval: 3) } else { expect(content) }
            keep("table-\(key)")
            leaveEntry()
        }
        #if os(iOS)
        open("Tools", "")
        keep("tools")
        #endif
        openPlace("calculator_title")
        write("H2SO4\n")
        expect("98.0")
        keep("tool-molar-mass")
        leaveEntry()
        openPlace("dictionary")
        expect("Density")
        keep("dictionary")
    }

    func testLearn() {
        start()
        open("Learn", "learn")
        expect("Your guides")
        Thread.sleep(forTimeInterval: 4)
        keep("learn")
        scrollDown()
        keep("learn-2")
        tap(app.textFields["Search guides and articles"].firstMatch)
        app.textFields["Search guides and articles"].firstMatch.typeText("electron configuration\n")
        tap(button(startingWith: "Electron"))
        expect("Contents")
        Thread.sleep(forTimeInterval: 4)
        keep("reader")
        scrollDown()
        keep("reader-2")
    }

    func testGame() {
        start(["debug_xp": "80"])
        open("Learn", "learn")
        tap(app.buttons["Flashcards"].firstMatch)
        expect("Total XP")
        keep("flashcards")
        tap(button(startingWith: "Next game"))
        XCTAssertTrue(app.staticTexts["1/8"].waitForExistence(timeout: 15))
        keep("quiz")
        press(app.buttons.matching(identifier: "answer").firstMatch)
        keep("quiz-answer")
        XCTAssertTrue(app.staticTexts["2/8"].waitForExistence(timeout: 10))
        keep("quiz-2")
    }

    func testOtherPages() {
        start()
        open("Get PRO", "pro")
        expect("More data for every element")
        keep("pro")
        open("Home", "home")
        tap(app.buttons["Account"].firstMatch)
        expect("Usage Statistics")
        keep("account")
        #if os(iOS)
        goBack()
        tap(app.buttons["Settings"].firstMatch)
        expect("Themes")
        keep("settings")
        #else
        app.typeKey(",", modifierFlags: .command)
        expect("Themes")
        keep("settings")
        #endif
    }

    func testIntroduction() {
        start(["introduction_shown": "0"])
        expect("Welcome to Atomic")
        for page in 1...3 {
            keep("introduction-\(page)")
            press(app.buttons["Next"].firstMatch)
        }
        XCTAssertTrue(app.buttons["Get Started"].firstMatch.waitForExistence(timeout: 5))
        keep("introduction-4")
        #if os(iOS)
        // Upright, where the picture has less room.
        press(app.buttons["Back"].firstMatch)
        XCUIDevice.shared.orientation = .portrait
        keep("introduction-upright")
        #endif
    }

    /// Beside the app, which stays in use.
    func testChat() {
        start(["debug_tier": "pro+"])
        XCTAssertTrue(button(startingWith: "Hydrogen").waitForExistence(timeout: 20))
        tap(app.buttons["ask-atomic"].firstMatch)
        expect("chemistry buddy")
        keep("chat")
        ask("How does electronegativity vary across the periodic table?")
        expect("99 elements")
        Thread.sleep(forTimeInterval: 2)
        keep("chat-heat-map")
        ask("Tell me about gold")
        tap(app.descendants(matching: .any).matching(identifier: "chat-tile").firstMatch)
        expect("Overview")
        keep("chat-element")
    }

    #if os(iOS)
    func testUpright() {
        start()
        XCUIDevice.shared.orientation = .portrait
        XCTAssertTrue(button(startingWith: "Hydrogen").waitForExistence(timeout: 20))
        keep("upright-home")
        tap(button(startingWith: "Carbon"))
        expect("Overview")
        Thread.sleep(forTimeInterval: 3)
        keep("upright-element")
        goBack()
        open("Learn", "")
        expect("Your guides")
        Thread.sleep(forTimeInterval: 3)
        keep("upright-learn")
    }
    #else
    /// The smallest window still has the whole table.
    func testSmallWindow() {
        start()
        XCTAssertTrue(button(startingWith: "Hydrogen").waitForExistence(timeout: 20))
        let corner = app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 1)).withOffset(CGVector(dx: -2, dy: -2))
        corner.click(forDuration: 0.2, thenDragTo: corner.withOffset(CGVector(dx: -900, dy: -600)))
        XCTAssertTrue(button(startingWith: "Oganesson").isHittable)
        XCTAssertTrue(button(startingWith: "Lawrencium").isHittable)
        keep("small-home")
        press(button(startingWith: "Iron"))
        expect("Overview")
        Thread.sleep(forTimeInterval: 3)
        keep("small-element")
    }

    /// The menus act on the window.
    func testMenus() {
        start()
        XCTAssertTrue(button(startingWith: "Hydrogen").waitForExistence(timeout: 20))
        app.typeKey("f", modifierFlags: .command)
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.click()
        field.typeText("gold")
        expect("Gold")
        keep("search")
        app.typeKey("2", modifierFlags: .command)
        expect("Your guides")
        app.typeKey("r", modifierFlags: .command)
        XCTAssertTrue(app.buttons["Isotopes"].firstMatch.waitForExistence(timeout: 10))
    }
    #endif
}
