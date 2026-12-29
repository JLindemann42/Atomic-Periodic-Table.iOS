import XCTest

/// Ask Atomic on an iPhone, where it is a sheet over the app.
@MainActor
final class ChatScreenTests: ScreenTestCase {
    #if os(iOS)
    private func openChat() {
        tap(app.buttons["ask-atomic"].firstMatch)
        expect("chemistry buddy")
    }

    func testElementAnswer() {
        launch(settings: ["debug_tier": "pro+"])
        openChat()
        keepScreenshot("chat-greeting")
        ask("Tell me about gold")
        expect("Transition Metals")
        keepScreenshot("chat-element")
        tap(app.buttons.matching(identifier: "chat-tile").firstMatch)
        expect("Overview")
    }

    func testDrawings() {
        keepPictures([
            ("shells", "electron shells of carbon"), ("crystal", "What is the crystal structure of iron?"),
            ("hazard", "is sodium flammable?"), ("emission", "What is the emission spectrum of hydrogen?"),
        ])
    }

    func testCharts() {
        keepPictures([
            ("poisson", "What is the Poisson's ratio of iron?"), ("ionization", "ionization energies of sodium"),
            ("isotopes", "How many isotopes does carbon have?"),
        ])
    }

    func testWideCharts() {
        keepPictures([
            ("abundance", "How abundant is iron?"), ("trend", "how does melting point change down group 1"),
            ("heat-map", "How does electronegativity vary across the periodic table?"),
        ])
    }

    /// Cards beside each other, and cards each at their place in the text.
    func testSeveralCards() {
        keepPictures([
            ("row", "show me the electron shell of gold and silver"),
            ("places", "show the crystal structure of iron and the emission spectrum of neon"),
        ])
    }

    private func keepPictures(_ questions: [(name: String, question: String)]) {
        launch(settings: ["debug_tier": "pro+"])
        openChat()
        for (name, question) in questions {
            tap(app.buttons["New chat"].firstMatch)
            expect("chemistry buddy")
            ask(question)
            let card = app.descendants(matching: .any).matching(identifier: "chat-card").firstMatch
            XCTAssertTrue(card.waitForExistence(timeout: 20), question)
            app.swipeUp(velocity: .slow)
            Thread.sleep(forTimeInterval: 1)
            keepScreenshot("chat-\(name)")
        }
    }

    func testQuiz() {
        launch(settings: ["debug_tier": "pro+"])
        openChat()
        ask("quiz me on noble gases")
        let options = app.buttons.matching(identifier: "chat-option")
        XCTAssertTrue(options.firstMatch.waitForExistence(timeout: 20))
        keepScreenshot("chat-quiz")
        for turn in 1...5 {
            Thread.sleep(forTimeInterval: 1.5)
            // The last one belongs to the question that waits.
            options.element(boundBy: options.count - 1).tap()
            if turn == 1 {
                expect("Question 2 of 5")
                keepScreenshot("chat-quiz-answered")
            }
        }
        expect("XP earned")
        keepScreenshot("chat-quiz-score")
    }

    func testFreeTier() {
        launch()
        openChat()
        XCTAssertTrue(app.descendants(matching: .any)["chat-allowance"].firstMatch.label.hasSuffix("/16"))
        ask("How does electronegativity vary across the periodic table?")
        expect("Unlock visual answers")
        keepScreenshot("chat-free")
        ask("asdf qwer")
        expect("Send this question")
        keepScreenshot("chat-declined")
        tap(app.buttons["Chat history"].firstMatch)
        expect("Chat history is a PRO feature")
        keepScreenshot("chat-history-free")
    }

    func testHistoryAndActions() {
        launch(settings: ["debug_tier": "pro+"])
        tap(app.buttons["ask-atomic"].firstMatch)
        tap(app.buttons["New chat"].firstMatch)
        expect("chemistry buddy")
        ask("balance H2 + O2 -> H2O")
        tap(app.buttons["Open Equation Balancer"].firstMatch)
        XCTAssertTrue(app.navigationBars["Equation Balancer"].firstMatch.waitForExistence(timeout: 10))
        expect("2")
        keepScreenshot("chat-to-balancer")
        tap(app.buttons["ask-atomic"].firstMatch)
        tap(app.buttons["Chat history"].firstMatch)
        expect("balance H2 + O2")
        keepScreenshot("chat-history")
    }

    func testDarkAndSwedish() {
        launch(language: "sv", settings: ["debug_tier": "pro+", "theme": "dark"])
        tap(app.buttons["ask-atomic"].firstMatch)
        ask("Hur många isotoper har kol?")
        expect("Isotoper av Kol")
        Thread.sleep(forTimeInterval: 2)
        keepScreenshot("chat-dark-swedish")
    }
    #endif
}
