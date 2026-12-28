/// One game: its questions, the answers given and the XP they earn.
public struct GameSession: Sendable {
    public struct Answer: Identifiable, Equatable, Sendable {
        public let id: Int
        public let question: QuizQuestion
        /// Nil when the time ran out.
        public let picked: String?
        public var isCorrect: Bool { picked == question.answer }
    }

    /// A game of one category, or an exam.
    public enum Kind: Hashable, Sendable {
        case category(GameCategory)
        case exam(GameExam)

        public var key: String {
            switch self {
            case .category(let category): category.key
            case .exam(let exam): exam.key
            }
        }

        public var isExam: Bool { if case .exam = self { true } else { false } }

        public func questionCount(_ difficulty: GameDifficulty) -> Int {
            switch self {
            case .category: difficulty.questionCount
            case .exam(let exam): exam.questionCount(difficulty)
            }
        }
    }

    public let kind: Kind
    public let difficulty: GameDifficulty
    public let questions: [QuizQuestion]
    /// What PRO+ levels add, in percent.
    public let bonusPercent: Int
    public private(set) var answers: [Answer] = []

    private var plainXP = 0
    /// With the bonus.
    public private(set) var earnedXP = 0

    public init(kind: Kind, difficulty: GameDifficulty, questions: [QuizQuestion], bonusPercent: Int) {
        self.kind = kind
        self.difficulty = difficulty
        self.questions = questions
        self.bonusPercent = bonusPercent
    }

    public var current: QuizQuestion? { answers.count < questions.count ? questions[answers.count] : nil }
    /// Whether every question was answered. Running out of lives or leaving ends a game that is not finished.
    public var isFinished: Bool { !questions.isEmpty && answers.count == questions.count }
    public var correctCount: Int { answers.filter(\.isCorrect).count }
    public var isPerfect: Bool { isFinished && correctCount == questions.count }

    /// XP for one right answer, before the bonus.
    public func xp(for question: QuizQuestion) -> Int { Int((Double(question.baseXP) * difficulty.multiplier).rounded()) }

    public var examXP: Int { Int((Double(GameCatalog.examXP) * difficulty.multiplier).rounded()) }

    /// Answers the current question; nil is no answer in time. Returns the XP it gave.
    public mutating func answer(_ picked: String?, progress: inout PlayerProgress, tier: Tier) -> Int {
        guard let question = current else { return 0 }
        let answer = Answer(id: answers.count, question: question, picked: picked)
        answers.append(answer)
        if answer.isCorrect { return award(xp(for: question), &progress) }
        progress.loseLives(difficulty.livesLost, tier)
        return 0
    }

    /// Ends the game, however it ended. The extra XP is for a game whose questions were all answered.
    public mutating func finish(progress: inout PlayerProgress) {
        if isFinished {
            _ = award(GameCatalog.completionXP, &progress)
            if isPerfect { _ = award(GameCatalog.perfectXP, &progress) }
            if kind.isExam {
                _ = award(examXP, &progress)
                progress.recordExam(kind.key, correct: correctCount, of: questions.count)
            }
            progress.recordCompleted()
        }
        if !answers.isEmpty { progress.recordPlay(kind.key) }
    }

    /// The bonus is worked out on the game's total, so that the rounding does not depend on the number of answers.
    private mutating func award(_ amount: Int, _ progress: inout PlayerProgress) -> Int {
        plainXP += amount
        let added = XPBonus.adding(bonusPercent, to: plainXP) - earnedXP
        earnedXP += added
        progress.addXP(added)
        return added
    }
}
