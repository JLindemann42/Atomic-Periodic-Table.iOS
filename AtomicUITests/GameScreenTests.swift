#if os(iOS)
import XCTest

/// The flashcards, and the introduction.
@MainActor
final class GameScreenTests: ScreenTestCase {
    private func openFlashcards() {
        openTab(.learn)
        tap(app.buttons["Flashcards"])
        expect("Total XP")
    }

    func testFlashcards() {
        launch(settings: ["debug_tier": "pro+", "debug_xp": "9000"])
        openFlashcards()
        if app.alerts.firstMatch.waitForExistence(timeout: 3) {
            keepScreenshot("flashcards-bonus")
            app.alerts.buttons.firstMatch.tap()
        }
        for page in 1...4 {
            keepScreenshot("flashcards-\(page)")
            app.swipeUp()
        }
    }

    /// Plays a game to its end, always with the first answer.
    func testGame() {
        launch(settings: ["debug_xp": "80"])
        openFlashcards()
        keepScreenshot("flashcards-free")
        tap(app.buttons["Easy"])
        tap(button(startingWith: "Next game"))
        for question in 1...8 {
            let place = app.staticTexts["\(question)/8"]
            XCTAssertTrue(place.waitForExistence(timeout: 15), "Question \(question) did not come")
            if question == 1 { keepScreenshot("quiz") }
            app.buttons.matching(identifier: "answer").firstMatch.tap()
            if question == 1 { keepScreenshot("quiz-answer") }
        }
        expect("Score")
        keepScreenshot("quiz-results")
        app.swipeUp()
        keepScreenshot("quiz-results-2")
        tap(app.buttons["OK"])
        if app.alerts.firstMatch.waitForExistence(timeout: 3) {
            keepScreenshot("level-up")
            app.alerts.buttons.firstMatch.tap()
        }
        expect("Total XP")
        keepScreenshot("flashcards-played")
    }

    func testLeavingAGame() {
        launch(settings: ["theme": "dark", "debug_xp": "80"])
        openFlashcards()
        tap(app.buttons["Shuffle game"])
        XCTAssertTrue(app.buttons["answer"].firstMatch.waitForExistence(timeout: 15))
        keepScreenshot("quiz-dark")
        tap(app.buttons["Leave"].firstMatch)
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 5))
        app.alerts.buttons["Leave"].tap()
        expect("Score: 0")
        tap(app.buttons["OK"])
        expect("Lives: 25")
    }

    func testIntroduction() {
        launch(settings: ["introduction_shown": "0"])
        expect("Welcome to Atomic")
        for page in 1...3 {
            keepScreenshot("introduction-\(page)")
            app.buttons["Next"].tap()
        }
        XCTAssertTrue(app.buttons["Get Started"].waitForExistence(timeout: 5))
        keepScreenshot("introduction-4")
        // On its side, where the picture is beside the text.
        XCUIDevice.shared.orientation = .landscapeLeft
        keepScreenshot("introduction-wide-4")
        app.buttons["Back"].tap()
        keepScreenshot("introduction-wide-3")
        XCUIDevice.shared.orientation = .portrait
    }
}
#endif
