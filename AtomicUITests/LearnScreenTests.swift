#if os(iOS)
import XCTest

/// Learn and its reader. The guides come from the homepage, so these need a connection.
@MainActor
final class LearnScreenTests: ScreenTestCase {
    private func openLearn(_ section: String? = nil) {
        openTab(.learn)
        if let section { tap(app.buttons[section]) }
    }

    func testSections() {
        launch()
        openLearn()
        expect("Your guides")
        Thread.sleep(forTimeInterval: 4)
        keepScreenshot("learn-all")
        for page in 2...4 {
            app.swipeUp()
            keepScreenshot("learn-all-\(page)")
        }
        tap(app.buttons["Guides"])
        expect("Introduction")
        Thread.sleep(forTimeInterval: 3)
        keepScreenshot("learn-guides")
        app.swipeUp()
        keepScreenshot("learn-guides-2")
        tap(app.buttons["Articles"])
        XCTAssertTrue(button(startingWith: "Atomic").waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 2)
        keepScreenshot("learn-articles")
    }

    func testSubjectAndSearch() {
        launch(settings: ["theme": "dark"])
        openLearn()
        expect("Your guides")
        tap(button(startingWith: "Physics"))
        expect("Intermediate")
        Thread.sleep(forTimeInterval: 3)
        keepScreenshot("learn-physics-dark")
        app.swipeUp()
        keepScreenshot("learn-physics-dark-2")
        app.swipeDown()
        tap(app.textFields["Search guides and articles"])
        app.typeText("electron")
        expect("Results")
        Thread.sleep(forTimeInterval: 2)
        keepScreenshot("learn-search-dark")
    }

    func testReader() {
        launch()
        openLearn()
        expect("Your guides")
        tap(app.textFields["Search guides and articles"])
        app.typeText("electron configuration\n")
        let guide = button(startingWith: "Electron")
        tap(guide)
        XCTAssertTrue(app.buttons["Contents"].waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 4)
        for page in 1...6 {
            keepScreenshot("guide-\(page)")
            app.swipeUp()
        }
        tap(app.buttons["Contents"])
        expect("1")
        keepScreenshot("guide-contents")
        app.cells.element(boundBy: 3).tap()
        keepScreenshot("guide-section-4")
        let drawing = app.buttons.matching(NSPredicate(format: "label CONTAINS 'neon' OR label CONTAINS 'Neon'")).firstMatch
        scroll(to: drawing)
        drawing.tap()
        Thread.sleep(forTimeInterval: 2)
        keepScreenshot("guide-drawing")
        tap(app.buttons["OK"])
        goBack()
        tap(app.buttons["Clear search"])
        app.swipeUp()
        keepScreenshot("learn-after-reading")
    }
}
#endif
