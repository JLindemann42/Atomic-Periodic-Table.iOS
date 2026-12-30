import XCTest
@testable import AtomicCore

final class FlashcardWidgetTests: XCTestCase {
    private func content(_ language: String) throws -> DailyContent {
        let repository = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try DailyContent(json: Data(contentsOf: repository.appendingPathComponent("AtomicWidgets/Daily/daily-\(language).json")))
    }

    private func cards(_ language: String = "en", level: Int, _ tier: Tier = .free) throws -> [QuizQuestion] {
        let maker = QuizMaker(
            table: ElementTable(try content(language)), difficulty: .easy, random: SystemRandomNumberGenerator()
        ) { key, values in ([key] + values).joined(separator: " ") }
        return FlashcardDeck.cards(maker, level: level, tier: tier)
    }

    private func deck(after previous: FlashcardDeck? = nil, counted: Int = 0) -> FlashcardDeck {
        let card = QuizQuestion(text: "Sodium?", answer: "Na", options: ["So", "Na", "S", "Sd"], baseXP: 10, category: "element_symbols")
        return FlashcardDeck([card, card], language: "en", after: previous, counted: counted)
    }

    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    private func day(_ number: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: number, hour: hour))!
    }

    // MARK: Cards

    func testTheWidgetsHaveEveryElement() throws {
        for language in SharedData.languages {
            let table = ElementTable(try content(language))
            XCTAssertEqual(table.elements.map(\.number), Array(1...118), language)
            XCTAssertEqual(table.element(key: "sodium")?.symbol, "Na", language)
        }
        XCTAssertEqual(ElementTable(try content("sv")).element(key: "hydrogen")?.name, "Väte")
    }

    func testCardsAreGood() throws {
        for language in SharedData.languages {
            for _ in 1...10 {
                let cards = try cards(language, level: 50, .proPlus)
                XCTAssertEqual(cards.count, FlashcardDeck.size)
                for card in cards {
                    XCTAssertTrue((2...4).contains(card.options.count), "\(card)")
                    XCTAssertEqual(Set(card.options).count, card.options.count, "\(card)")
                    XCTAssertTrue(card.options.contains(card.answer), "\(card)")
                }
            }
        }
    }

    func testCardsAreFromTheUnlockedGames() throws {
        func games(_ level: Int, _ tier: Tier = .free) throws -> Set<String> {
            Set(try (1...20).flatMap { _ in try cards(level: level, tier) }.map(\.category))
        }
        XCTAssertEqual(try games(1), ["element_symbols", "element_names", "element_classifications", "odd_one_out_series"])
        XCTAssertTrue(try games(5).contains("atomic_number"))
        XCTAssertFalse(try games(50).contains("periodic_group"))
        XCTAssertTrue(try games(50, .proPlus).contains("periodic_group"))
    }

    // MARK: Playing

    func testARightAnswerGivesXPOnce() {
        var deck = deck()
        XCTAssertEqual(deck.number, 1)
        deck.answer(card: 1, option: 1, bonus: 15, at: day(1))
        deck.answer(card: 1, option: 1, bonus: 15, at: day(1))
        XCTAssertTrue(deck.isAnswered && deck.isRight)
        XCTAssertEqual(deck.gainedXP, 12)
        XCTAssertEqual(deck.answers, [FlashcardDeck.Answer(card: 1, xp: 12, date: day(1))])
        XCTAssertFalse(deck.unanswered.isAnswered)
    }

    func testAWrongAnswerGivesNoXP() {
        var deck = deck()
        deck.answer(card: 1, option: 0, bonus: 0, at: day(1))
        XCTAssertTrue(deck.isAnswered && !deck.isRight)
        XCTAssertEqual(deck.answers.map(\.xp), [0])
    }

    func testLateTapsDoNothing() {
        var deck = deck()
        deck.next(after: 1)
        XCTAssertEqual(deck.number, 1, "not answered yet")
        deck.answer(card: 1, option: 9, bonus: 0)
        XCTAssertFalse(deck.isAnswered, "no such option")
        deck.answer(card: 1, option: 1, bonus: 0)
        deck.next(after: 1)
        deck.next(after: 1)
        XCTAssertEqual(deck.number, 2)
        XCTAssertFalse(deck.isAnswered)
        deck.answer(card: 1, option: 1, bonus: 0)
        XCTAssertFalse(deck.isAnswered, "the card before")
    }

    func testANewDeckKeepsWhatIsNotCounted() {
        var old = deck()
        old.answer(card: 1, option: 1, bonus: 0)
        old.next(after: 1)
        old.answer(card: 2, option: 0, bonus: 0)
        old.next(after: 2)
        XCTAssertNil(old.card)
        let new = deck(after: old, counted: 1)
        XCTAssertEqual(new.answers.map(\.card), [2])
        XCTAssertEqual(new.number, 4)
        XCTAssertEqual(deck(counted: 7).number, 8, "goes on even when the old deck is gone")
    }

    func testASavedDeckComesBack() throws {
        var deck = deck()
        deck.answer(card: 1, option: 2, bonus: 0, at: day(1))
        let snapshot = WidgetSnapshot(progress: PlayerProgress(xp: 500), tier: .proPlus, counted: 3)
        XCTAssertEqual(try JSONDecoder().decode(FlashcardDeck.self, from: JSONEncoder().encode(deck)), deck)
        XCTAssertEqual(try JSONDecoder().decode(WidgetSnapshot.self, from: JSONEncoder().encode(snapshot)), snapshot)
    }

    // MARK: Progress

    func testAnswersAreCountedOnce() {
        var deck = deck()
        deck.answer(card: 1, option: 1, bonus: 0)
        let before = WidgetSnapshot(progress: PlayerProgress(xp: 100))
        XCTAssertEqual(before.progress(with: deck).xp, 110)
        XCTAssertEqual(before.progress(with: deck).streak(), 1)
        let after = WidgetSnapshot(progress: before.progress(with: deck), counted: 1)
        XCTAssertEqual(after.progress(with: deck).xp, 110)
        XCTAssertTrue(after.uncounted(deck).isEmpty)
    }

    func testAnswersCarryTheStreakOn() {
        var progress = PlayerProgress()
        progress.recordPlay("element_symbols", at: day(1), calendar: calendar)
        XCTAssertFalse(progress.hasPlayed(on: day(2), calendar: calendar))
        progress.take(FlashcardDeck.Answer(card: 1, xp: 0, date: day(2)), calendar: calendar)
        XCTAssertEqual(progress.streak(at: day(2), calendar: calendar), 2)
        XCTAssertTrue(progress.hasPlayed(on: day(2, hour: 23), calendar: calendar))
        // Counted after a game that was played later.
        progress.recordPlay("element_symbols", at: day(3), calendar: calendar)
        progress.take(FlashcardDeck.Answer(card: 2, xp: 10, date: day(2)), calendar: calendar)
        XCTAssertEqual(progress.streak(at: day(3), calendar: calendar), 3)
        XCTAssertEqual(progress.xp, 10)
    }

    func testTheWeekMarksTheDaysOfTheStreak() {
        var progress = PlayerProgress()
        func week(_ now: Date) -> String {
            (0...5).reversed().map { progress.isInStreak(daysAgo: $0, at: now, calendar: calendar) ? "x" : "-" }.joined()
        }
        XCTAssertEqual(week(day(1)), "------")
        for number in 1...3 { progress.recordPlay("element_symbols", at: day(number), calendar: calendar) }
        XCTAssertEqual(week(day(3)), "---xxx")
        XCTAssertEqual(week(day(4)), "--xxx-")
        XCTAssertEqual(week(day(5)), "------")
    }

    func testTheNextGames() {
        var progress = PlayerProgress()
        XCTAssertEqual(progress.nextGames(.free, count: 2).map(\.key), ["element_symbols", "element_names"])
        progress.recordPlay("element_symbols", at: day(1))
        XCTAssertEqual(progress.nextGames(.free, count: 2).first?.key, "element_names")
        for (index, game) in GameCatalog.unlocked(level: 1, tier: .free).enumerated() {
            progress.recordPlay(game.key, at: day(20 - index))
            XCTAssertEqual(progress.nextGames(.free, count: 1).first, progress.nextGame(.free))
        }
    }
}
