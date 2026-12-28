import XCTest

/// Helpers for the tests that open every screen, check that its content is there and keep a screenshot. They run by
/// hand on GitHub: the "Screenshots" workflow, which gives each class its own simulator.
@MainActor
class ScreenTestCase: XCTestCase {
    enum Tab: Int {
        case home, tables, tools, learn, pro
    }

    let app = XCUIApplication()

    /// - Parameters:
    ///   - settings: values for the app's `UserDefaults`, for this launch only.
    ///   - keepsDisplayMode: true to let the test change what the tiles show. The app remembers that, so the other
    ///     tests have it set for them.
    func launch(language: String = "en", settings: [String: String] = [:], keepsDisplayMode: Bool = false) {
        var usual = ["introduction_shown": "1"]
        if !keepsDisplayMode { usual["display_mode"] = "name" }
        let settings = settings.merging(usual) { given, _ in given }
        // One broken screen should not hide the others.
        continueAfterFailure = true
        app.launchArguments = ["-AppleLanguages", "(\(language))", "-AppleLocale", language]
            + settings.flatMap { ["-\($0.key)", $0.value] }
        app.launch()
    }

    private func screenshot() -> XCUIScreenshot {
        #if os(macOS)
        app.windows.firstMatch.screenshot()
        #else
        // The app's own picture is cut off on an iPad that lies on its side.
        XCUIDevice.shared.orientation.isLandscape ? XCUIScreen.main.screenshot() : app.screenshot()
        #endif
    }

    /// A failure is hard to understand without what was on the screen.
    nonisolated override func record(_ issue: XCTIssue) {
        MainActor.assumeIsolated {
            let test = name.split(separator: " ").last.map { String($0.dropLast()) } ?? "test"
            let attachment = XCTAttachment(screenshot: screenshot())
            attachment.name = "failed-\(test)-\(testRun?.failureCount ?? 0)"
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        super.record(issue)
    }

    func keepScreenshot(_ name: String) {
        // Lets pushes and pictures finish.
        Thread.sleep(forTimeInterval: 1)
        let attachment = XCTAttachment(screenshot: screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func element(containing text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    func button(startingWith text: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", text)).firstMatch
    }

    func expect(_ text: String, line: UInt = #line) {
        #if os(macOS)
        // A Mac has the words of a text as its value, and those of a control as its label.
        let shown = app.staticTexts.matching(NSPredicate(format: "value CONTAINS %@", text)).firstMatch
        let isShown = shown.waitForExistence(timeout: 10) || element(containing: text).exists
        #else
        let isShown = element(containing: text).waitForExistence(timeout: 10)
        #endif
        XCTAssertTrue(isShown, "\"\(text)\" is not shown", line: line)
    }

    /// Lists only create the rows that are near the screen, so one further down has to be scrolled to.
    func scroll(to element: XCUIElement, line: UInt = #line) {
        for _ in 0..<12 where !(element.exists && element.isHittable) { scrollDown() }
        XCTAssertTrue(element.exists && element.isHittable, "Not found by scrolling", line: line)
    }

    func scrollDown() {
        #if os(macOS)
        app.windows.firstMatch.scroll(byDeltaX: 0, deltaY: -400)
        #else
        app.swipeUp()
        #endif
    }

    func tap(_ element: XCUIElement, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: 20), "Not there to tap", line: line)
        press(element)
    }

    func press(_ element: XCUIElement) {
        #if os(macOS)
        element.click()
        #else
        element.tap()
        #endif
    }

    /// Writes a question to Ask Atomic, which has to be open, and sends it.
    func ask(_ question: String, line: UInt = #line) {
        let field = app.descendants(matching: .any).matching(identifier: "chat-field").firstMatch
        tap(field, line: line)
        field.typeText(question)
        tap(app.descendants(matching: .any).matching(identifier: "chat-send").firstMatch, line: line)
    }

    #if os(iOS)
    func openEntry(_ titleKey: String, line: UInt = #line) {
        let entry = app.descendants(matching: .any).matching(identifier: titleKey).firstMatch
        _ = entry.waitForExistence(timeout: 10)
        scroll(to: entry, line: line)
        entry.tap()
    }

    func openTab(_ tab: Tab, line: UInt = #line) { tap(app.tabBars.buttons.element(boundBy: tab.rawValue), line: line) }

    func goBack() { app.navigationBars.buttons.element(boundBy: 0).tap() }

    /// A panel closes when it is pulled down by its title.
    func closePanel() {
        let title = app.navigationBars.element(boundBy: app.navigationBars.count - 1)
        let start = title.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: 600)))
        Thread.sleep(forTimeInterval: 1)
    }
    #endif
}
