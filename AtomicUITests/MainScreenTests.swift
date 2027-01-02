#if os(iOS)
import XCTest

/// The table, the element page, settings and the main screens.
@MainActor
final class MainScreenTests: ScreenTestCase {
    func testHome() {
        launch(keepsDisplayMode: true)
        XCTAssertTrue(button(startingWith: "Hydrogen").waitForExistence(timeout: 20))
        XCTAssertEqual(app.tabBars.buttons.count, 5)
        keepScreenshot("home")

        app.swipeLeft()
        app.swipeUp()
        keepScreenshot("home-scrolled")

        tap(app.buttons["Display Mode"])
        expect("Random Element")
        keepScreenshot("display-mode")
        tap(button(startingWith: "Electronegativity"))
        expect("Gold, 2.54")
        keepScreenshot("home-electronegativity")
        tap(app.buttons["Display Mode"])
        tap(button(startingWith: "Element Groups"))
        keepScreenshot("home-groups")

    }

    func testRandomElement() {
        launch()
        tap(app.buttons["Display Mode"])
        tap(app.buttons["Random Element"])
        XCTAssertTrue(app.buttons["Isotopes"].waitForExistence(timeout: 10))
        goBack()
        tap(app.buttons["Account"])
        app.swipeUp()
        app.swipeUp()
        expect("Element of Surprise!")
        let surprise = element(containing: "Element of Surprise!")
        XCTAssertEqual(surprise.value as? String, "1/1")
        keepScreenshot("account-surprise")
    }

    func testMainScreens() {
        launch()
        openTab(.pro)
        expect("More data for every element")
        keepScreenshot("pro")
        app.swipeUp()
        keepScreenshot("pro-table")
        openTab(.home)
        tap(app.buttons["Account"])
        expect("Usage Statistics")
        keepScreenshot("account")
        app.swipeUp()
        keepScreenshot("account-achievements")
        app.swipeUp()
        keepScreenshot("account-end")
        goBack()
        XCTAssertFalse(app.tabBars.buttons.element(boundBy: Tab.pro.rawValue).isSelected)
        tap(app.buttons["brand"])
        XCTAssertTrue(app.tabBars.buttons.element(boundBy: Tab.pro.rawValue).isSelected)
    }

    func testAccountPage() {
        launch(settings: ["debug_account": ""])
        tap(app.buttons["Account"])
        expect("Sign in with Google")
        expect("Sign in with Microsoft")
        keepScreenshot("account-sign-in")
        app.terminate()
        launch(settings: ["debug_account": "Ada Example", "debug_tier": "pro+"])
        tap(app.buttons["Account"])
        expect("Ada Example")
        expect("Progress synced")
        keepScreenshot("account-signed-in")
        for _ in 0..<4 { app.swipeUp() }
        expect("Sync Now")
        keepScreenshot("account-signed-in-end")
        tap(app.buttons["Delete Account"].firstMatch)
        expect("cannot be undone")
        keepScreenshot("account-delete")
    }

    /// The top bar has to answer as soon as a tab is chosen.
    func testTopBarAfterSwitchingTabs() {
        launch()
        for pause in [0.0, 0, 2, 2] {
            openTab(.pro)
            openTab(.home)
            Thread.sleep(forTimeInterval: pause)
            tap(app.buttons["Account"])
            let isOpen = element(containing: "User Page").waitForExistence(timeout: 3)
            XCTAssertTrue(isOpen, "Account did not open \(pause) s after the tab")
            if isOpen { goBack() } else { keepScreenshot("lost-tap") }
        }
    }

    func testSearchAndElementPage() {
        launch(settings: ["debug_tier": "pro+"])
        tap(app.buttons["Search Elements"])
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 20))
        search.typeText("iron")
        XCTAssertTrue(button(startingWith: "Iron").waitForExistence(timeout: 10))
        keepScreenshot("search")
        button(startingWith: "Iron").tap()
        expect("Atomic Weight")
        for page in 1...9 {
            keepScreenshot("element-\(page)")
            app.swipeUp()
        }
        tap(app.buttons["Isotopes"].firstMatch)
        expect("Fe-45")
        keepScreenshot("element-isotopes")
        closePanel()

        tap(app.buttons["Select Element to Compare"])
        tap(button(startingWith: "Hydrogen"))
        XCTAssertTrue(app.navigationBars["Iron – Hydrogen"].waitForExistence(timeout: 10))
        keepScreenshot("compare")
        app.swipeUp()
        keepScreenshot("compare-properties")
        tap(app.buttons["Exit Comparison"])
        tap(app.buttons["Cobalt"])
        XCTAssertTrue(app.navigationBars["Cobalt"].waitForExistence(timeout: 10))
    }

    /// The card comes first here, so that it is on the first page or the one after it.
    private func openUses(
        of key: String, named name: String, language: String = "en", theme: String = "light", search: String = "Search Elements",
        showing texts: [String]
    ) {
        launch(language: language, settings: ["card_order": "uses", "theme": theme, "debug_tier": "pro+"])
        tap(app.buttons[search].firstMatch)
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 20))
        field.typeText(key)
        tap(button(startingWith: name))
        XCTAssertTrue(app.navigationBars[name].waitForExistence(timeout: 10))
        // A full swipe can go past the whole card.
        let last = element(containing: texts.last ?? name)
        for _ in 0..<12 where !(last.exists && last.isHittable) { app.swipeUp(velocity: .slow) }
        texts.forEach { expect($0) }
        keepScreenshot("uses-\(key)-\(language)-\(theme)")
    }

    func testUsesAndSources() {
        openUses(of: "aluminium", named: "Aluminium", showing: ["Aircraft parts", "Bauxite", "China (2025)", "No known biological role"])
        tap(app.buttons["Select Element to Compare"])
        tap(button(startingWith: "Hydrogen"))
        XCTAssertTrue(app.navigationBars["Aluminium – Hydrogen"].waitForExistence(timeout: 10))
        scroll(to: element(containing: "Part of water"))
        expect("Ammonia production")
        keepScreenshot("uses-compare")
        app.terminate()
        openUses(of: "oganesson", named: "Oganesson", theme: "dark", showing: ["Bombarding californium", "No known biological role"])
    }

    func testUsesAndSourcesInOtherLanguages() {
        openUses(
            of: "nitrogen", named: "Kväve", language: "sv", theme: "dark", search: "Sök element",
            showing: ["Gödselmedel", "Kina, som ammoniak (2025)", "Ingår i proteiner"])
        app.terminate()
        // The longest text there is.
        openUses(
            of: "tungsten", named: "Tungsteno", language: "fil", search: "Maghanap ng Elemento",
            showing: ["mga piyesa ng pugon", "Tsina (2025)", "Ginagamit ng ilang bakterya"])
        app.terminate()
        openUses(
            of: "aluminium", named: "ایلومینیم", language: "ur", showing: ["ہوائی جہاز", "باکسائٹ", "کوئی معلوم حیاتیاتی کردار نہیں"])
    }

    func testPanelsOfTheElementPage() {
        launch()
        tap(app.buttons["Hydrogen"])
        expect("Atomic Weight")
        // The picture is from the web.
        Thread.sleep(forTimeInterval: 2)
        keepScreenshot("element-free")
        let shells = button(startingWith: "Electron Shell")
        scroll(to: shells)
        shells.tap()
        expect("Electron Configuration")
        keepScreenshot("element-shells")
        closePanel()
        let energies = button(startingWith: "Ionization")
        scroll(to: energies)
        energies.tap()
        expect("13.59")
        keepScreenshot("element-ionization")
    }

    func testSettings() {
        launch()
        tap(app.buttons["Settings"])
        expect("Offline Mode")
        keepScreenshot("settings")
        for (row, content) in [
            ("Favorite Bar", "Atomic Weight"), ("Detail Card Order", "Temperatures"), ("Table Units", "Kelvin"), ("Report Issue", "Submit issue"),
            ("Licenses", "GNU"), ("Credits", "Giancarlo"), ("Information", "Current Version"),
        ] {
            let row = button(startingWith: row)
            scroll(to: row)
            row.tap()
            expect(content)
            keepScreenshot("settings-\(content)")
            goBack()
        }
        keepScreenshot("settings-end")
    }

    func testSwedishInDark() {
        launch(language: "sv", settings: ["theme": "dark"])
        XCTAssertTrue(app.buttons["Väte"].waitForExistence(timeout: 20))
        keepScreenshot("sv-dark-home")
        app.buttons["Väte"].tap()
        XCTAssertTrue(app.navigationBars["Väte"].waitForExistence(timeout: 10))
        keepScreenshot("sv-dark-element")
        goBack()
        openTab(.tables)
        keepScreenshot("sv-dark-tables")
    }

    func testUrduRunsRightToLeft() {
        launch(language: "ur")
        XCTAssertTrue(app.tabBars.buttons.firstMatch.waitForExistence(timeout: 20))
        keepScreenshot("ur-home")
        openTab(.tables)
        keepScreenshot("ur-tables")
    }
}
#endif
