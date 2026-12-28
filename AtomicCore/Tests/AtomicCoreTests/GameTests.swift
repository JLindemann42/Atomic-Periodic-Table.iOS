import XCTest
@testable import AtomicCore

final class GameTests: XCTestCase {
    /// The same numbers every time.
    private struct Seeded: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
    }

    private func maker(_ difficulty: GameDifficulty = .easy, seed: UInt64 = 1) throws -> QuizMaker<Seeded> {
        QuizMaker(table: try SharedData.english.get(), difficulty: difficulty, random: Seeded(state: seed)) { key, values in
            ([key] + values).joined(separator: " ")
        }
    }

    func testEveryCategoryMakesGoodQuestions() throws {
        for category in GameCatalog.boxes.flatMap(\.categories) {
            for difficulty in GameDifficulty.allCases {
                var maker = try maker(difficulty)
                let questions = maker.questions(for: .category(category), count: difficulty.questionCount)
                XCTAssertEqual(questions.count, difficulty.questionCount, category.key)
                for question in questions {
                    XCTAssertTrue((2...4).contains(question.options.count), "\(question)")
                    XCTAssertEqual(Set(question.options).count, question.options.count, "\(question)")
                    XCTAssertTrue(question.options.contains(question.answer), "\(question)")
                    XCTAssertFalse(question.options.contains { $0.isEmpty || $0 == "---" }, "\(question)")
                }
            }
        }
    }

    func testExams() throws {
        XCTAssertEqual(GameCatalog.exams.map(\.topLevel), [9, 19, 29, 39, 49])
        for exam in GameCatalog.exams {
            var maker = try maker(.hard)
            let questions = maker.questions(for: .exam(exam), count: exam.questionCount(.hard))
            XCTAssertEqual(questions.count, exam.questionCount(.hard))
            // All categories come round before any comes back.
            let first = questions.prefix(min(questions.count, exam.categories.count)).map(\.category)
            XCTAssertGreaterThan(Set(first).count, first.count * 9 / 10)
        }
        XCTAssertEqual(GameCatalog.exams[0].questionCount(.easy), 12)
        XCTAssertTrue(GameCatalog.exam(after: GameCatalog.boxes[1]) == GameCatalog.exams[0])
    }

    func testComparisonsHaveAClearAnswer() throws {
        let table = try SharedData.english.get()
        var maker = try maker(.hard, seed: 7)
        let mass = Dictionary(uniqueKeysWithValues: table.elements.map { ($0.name, $0.atomicMass ?? 0) })
        let questions = maker.questions("superlative_highest", count: 60).filter { $0.text == "question_highest_atomic_mass" }
        XCTAssertFalse(questions.isEmpty)
        for question in questions {
            XCTAssertEqual(question.answer, question.options.max { (mass[$0] ?? 0) < (mass[$1] ?? 0) })
        }
        XCTAssertEqual(RankedFigure.value("Br2: 3.1028 (g/cm^3)"), 3.1028)
        XCTAssertEqual(RankedFigure.value("0.479 (Cl2) (kJ/mol)"), 0.479)
        XCTAssertNil(RankedFigure.value("160-350 (MPa)"))
        XCTAssertNil(RankedFigure.value("0.5 (graphite), 10.0 (diamond)"))
    }

    func testDecayNeverOffersBothBetaPlusAndCapture() throws {
        var maker = try maker(seed: 3)
        for question in maker.questions("isotope_decay", count: 100) {
            XCTAssertFalse(Set(question.options).isSuperset(of: ["decay_beta_plus ", "decay_electron_capture "].map(\.trimmed)))
        }
    }

    func testPositions() {
        XCTAssertEqual([1, 2, 3, 26, 57, 71, 72, 118].map(PeriodicPosition.group), [1, 18, 1, 8, nil, 3, 4, 18])
        XCTAssertEqual([1, 2, 3, 26, 57, 118].map(PeriodicPosition.period), [1, 1, 2, 4, 6, 7])
        XCTAssertEqual([2, 6, 26, 53].map(PeriodicPosition.valenceElectrons), [2, 4, nil, 7])
    }

    func testHalfLives() throws {
        XCTAssertEqual(HalfLife.seconds("8.718 (m)"), 8.718 * 60)
        XCTAssertEqual(HalfLife.seconds("18 minu-Tes"), 1080)
        XCTAssertEqual(HalfLife.seconds("2 million years"), 2e6 * 3.15576e7)
        XCTAssertEqual(try XCTUnwrap(HalfLife.seconds("570*10^-24 (s)")), 5.7e-22, accuracy: 1e-30)
        XCTAssertEqual(try XCTUnwrap(HalfLife.seconds("7.17(24)×10^5 (Years)")), 7.17e5 * 3.15576e7, accuracy: 1e6)
        XCTAssertNil(HalfLife.seconds("Stable"))
        // Nearly every isotope that is not stable has a half-life that can be read.
        let isotopes = try SharedData.english.get().elements.flatMap(\.isotopes)
        let unread = isotopes.filter { !$0.hasStableHalfLife && $0.halfLife != nil && $0.halfLifeSeconds == nil }
        XCTAssertLessThan(unread.count, 60, "\(unread.prefix(20).map { $0.halfLife ?? "" })")
    }

    // MARK: Levels

    func testLevels() {
        XCTAssertEqual([0, 89, 90, 4575, 5175].map(Levels.level), [1, 1, 2, 21, 22])
        XCTAssertEqual(Levels.level(xp: .max), 100)
        XCTAssertEqual(XPBonus.percent(xp: Levels.xp(for: 20), tier: .proPlus), 15)
        XCTAssertEqual(XPBonus.percent(xp: Levels.xp(for: 20), tier: .pro), 0)
        XCTAssertEqual(XPBonus.adding(5, to: 10), 11)
        XCTAssertEqual(BonusTrack(xp: 0), BonusTrack(xp: 0))
        XCTAssertEqual(BonusTrack(xp: 0)?.stops, [1, 4, 7, 10])
        XCTAssertEqual(BonusTrack(xp: Levels.xp(for: 9))?.stops, [7, 8, 9, 10])
        XCTAssertEqual(BonusTrack(xp: Levels.xp(for: 9))?.position, 2)
        XCTAssertNil(BonusTrack(xp: Levels.xp(for: 40)))
    }

    func testLives() {
        let start = Date(timeIntervalSince1970: 1_000_000)
        var player = PlayerProgress()
        XCTAssertEqual(player.lives(.free), 30)
        XCTAssertNil(player.lives(.proPlus))
        player.loseLives(7, .free, at: start)
        XCTAssertEqual(player.lives(.free), 23)
        XCTAssertEqual(player.nextRefill(.free), start.addingTimeInterval(600))
        player.refillLives(.free, at: start.addingTimeInterval(599))
        XCTAssertEqual(player.lives(.free), 23)
        player.refillLives(.free, at: start.addingTimeInterval(700))
        XCTAssertEqual(player.lives(.free), 28)
        XCTAssertEqual(player.nextRefill(.free), start.addingTimeInterval(1200))
        player.refillLives(.free, at: start.addingTimeInterval(5000))
        XCTAssertEqual(player.lives(.free), 30)
        XCTAssertNil(player.nextRefill(.free))
        player.loseLives(99, .free, at: start)
        XCTAssertFalse(player.canPlay(.free))
        XCTAssertTrue(player.canPlay(.proPlus))
    }

    func testStreak() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Europe/Stockholm"))
        let day = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 3, day: 28, hour: 23)))
        func after(_ days: Int) -> Date { calendar.date(byAdding: .day, value: days, to: day) ?? day }
        var player = PlayerProgress()
        XCTAssertEqual(player.streak(at: day, calendar: calendar), 0)
        for days in [0, 0, 1, 2] { player.recordPlay("block", at: after(days), calendar: calendar) }
        XCTAssertEqual(player.streak(at: after(3), calendar: calendar), 3)
        XCTAssertEqual(player.streak(at: after(4), calendar: calendar), 0)
        player.recordPlay("block", at: after(4), calendar: calendar)
        XCTAssertEqual(player.streak(at: after(4), calendar: calendar), 1)
        XCTAssertEqual(player.bestStreak, 3)
    }

    func testSession() throws {
        let category = GameCatalog.boxes[0].categories[0]
        let questions = ["H", "He"].map { QuizQuestion(text: $0, answer: $0, options: [$0, "x"], baseXP: 10, category: "element_symbols") }
        var player = PlayerProgress()
        var game = GameSession(kind: .category(category), difficulty: .medium, questions: questions, bonusPercent: 0)
        XCTAssertEqual(game.answer("H", progress: &player, tier: .free), 13)
        XCTAssertEqual(game.answer("He", progress: &player, tier: .free), 13)
        XCTAssertEqual(game.answer("He", progress: &player, tier: .free), 0)
        game.finish(progress: &player)
        XCTAssertTrue(game.isPerfect)
        XCTAssertEqual(player.xp, 76)
        XCTAssertEqual(game.earnedXP, 76)
        XCTAssertEqual(player.gamesCompleted, 1)
        XCTAssertEqual(player.nextGame(.free).key, "element_names")

        // Left halfway, after a wrong answer: no extra XP and no finished game.
        game = GameSession(kind: .category(category), difficulty: .hard, questions: questions, bonusPercent: 0)
        XCTAssertEqual(game.answer(nil, progress: &player, tier: .free), 0)
        game.finish(progress: &player)
        XCTAssertEqual(player.lives(.free), 28)
        XCTAssertEqual(player.gamesCompleted, 1)
        XCTAssertEqual(player.xp, 76)
    }

    func testProgressIsKept() throws {
        var player = PlayerProgress(xp: 300)
        player.loseLives(3, .free)
        player.recordPlay("block")
        player.recordExam("exam_5", correct: 9, of: 12)
        player.recordExam("exam_5", correct: 1, of: 12)
        XCTAssertEqual(player.examScores["exam_5"], 75)
        XCTAssertEqual(try JSONDecoder().decode(PlayerProgress.self, from: JSONEncoder().encode(player)), player)
    }
}
