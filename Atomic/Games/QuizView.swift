import AtomicCore
import SwiftUI

/// One game: questions with up to four answers, against the clock. It ends with the results.
struct QuizView: View {
    let kind: GameSession.Kind
    let table: ElementTable

    /// What leaving halfway costs.
    private static let leavingCost = 5
    /// How long the answer is shown before the next question.
    private static let pause = Duration.seconds(2)

    private struct Outcome {
        let picked: String?
        let isCorrect: Bool
        let xp: Int
    }

    @Environment(Player.self) private var player
    @Environment(Entitlements.self) private var entitlements
    @Environment(\.dismiss) private var dismiss
    @State private var game: GameSession?
    @State private var index = 0
    @State private var started = Date.now
    @State private var outcome: Outcome?
    @State private var hasNoQuestions = false
    @State private var isLeaving = false
    @State private var isOver = false

    var body: some View {
        Group {
            if let game, isOver {
                ResultsView(game: game) { dismiss() }
            } else {
                NavigationStack {
                    Group {
                        if let game { question(game) } else { ProgressView(L("quiz_loading")) }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(uiColor: .systemGroupedBackground))
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar { bar }
                }
            }
        }
        .interactiveDismissDisabled()
        .task { await prepare() }
        .alert(L("leave_game_title"), isPresented: $isLeaving) {
            Button(L("leave_game_confirm"), role: .destructive) {
                player.update { $0.loseLives(Self.leavingCost, entitlements.tier) }
                finish()
            }
            Button(L("leave_game_stay"), role: .cancel) {}
        } message: {
            Text(L("leave_game_message", Self.leavingCost))
        }
        .alert(L("quiz_no_questions"), isPresented: $hasNoQuestions) { Button(L("ok")) { dismiss() } }
    }

    @ToolbarContentBuilder private var bar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            // Nothing has been played while the questions are still being made, so leaving costs nothing.
            Button { if game == nil { dismiss() } else { isLeaving = true } } label: {
                Label(L("leave_game_confirm"), image: "ic_close")
            }
        }
        ToolbarItem(placement: .principal) {
            Text(kind.isExam ? L("exam_test_title") : category.map { label($0.titleKey) } ?? "").font(.headline)
        }
        ToolbarItem(placement: .topBarTrailing) {
            HStack(spacing: 5) {
                Image(systemName: "heart.fill").foregroundStyle(.red)
                Text(player.progress.lives(entitlements.tier).map { $0.formatted() } ?? "∞").bold()
            }
            .padding(.horizontal, 6)
            .fixedSize()
            .accessibilityElement(children: .combine)
        }
    }

    private var category: GameCategory? { if case .category(let category) = kind { category } else { nil } }

    // MARK: One question

    private func question(_ game: GameSession) -> some View {
        let question = game.questions[min(index, game.questions.count - 1)]
        return ScrollView {
            VStack(spacing: 24) {
                Text(verbatim: "\(index + 1)/\(game.questions.count)")
                    .font(.subheadline.bold())
                    .foregroundStyle(.secondary)
                Text(question.text)
                    .font(.title2.bold())
                    .multilineTextAlignment(.center)
                    .frame(minHeight: 90)
                TimelineView(.periodic(from: started, by: 0.1)) { time in
                    ProgressLine(share: outcome == nil ? 1 - time.date.timeIntervalSince(started) / game.difficulty.timeLimit : 0)
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 2), spacing: 12) {
                    ForEach(question.options, id: \.self) { answer($0, to: question) }
                }
                if let outcome { verdict(outcome, question, game.difficulty) }
            }
            .padding(20)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .task(id: index) {
            started = .now
            try? await Task.sleep(for: .seconds(game.difficulty.timeLimit))
            if !Task.isCancelled { pick(nil) }
        }
    }

    private func answer(_ option: String, to question: QuizQuestion) -> some View {
        let isRight = outcome != nil && option == question.answer
        let isWrong = outcome != nil && option == outcome?.picked && !isRight
        return Button { pick(option) } label: {
            Text(option)
                .font(.headline)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.6)
                .padding(12)
                .frame(maxWidth: .infinity, minHeight: 96)
                .foregroundStyle(isRight || isWrong ? Color.white : .primary)
                .background(
                    isRight ? Color.green : isWrong ? .red : Color(uiColor: .secondarySystemGroupedBackground),
                    in: .rect(cornerRadius: 18)
                )
        }
        .buttonStyle(.plain)
        // Not `disabled`, which would fade the answer that is to be seen.
        .allowsHitTesting(outcome == nil)
        .accessibilityIdentifier("answer")
    }

    private func verdict(_ outcome: Outcome, _ question: QuizQuestion, _ difficulty: GameDifficulty) -> some View {
        VStack(spacing: 4) {
            Text(L(outcome.isCorrect ? "correct" : outcome.picked == nil ? "time_up" : "wrong")).font(.title2.bold())
            Text(outcome.isCorrect ? L("result_xp_gained", outcome.xp) : plural("lives_lost_result", difficulty.livesLost))
        }
        .foregroundStyle(outcome.isCorrect ? Color.green : .red)
        .frame(maxWidth: .infinity)
        .learnCard()
        .transition(.scale(scale: 0.9).combined(with: .opacity))
    }

    // MARK: The game

    private func prepare() async {
        guard game == nil else { return }
        let (kind, table, difficulty) = (kind, table, player.difficulty)
        // Going through every element's data takes a moment.
        let questions = await Task.detached(priority: .userInitiated) {
            var maker = QuizMaker(table: table, difficulty: difficulty, random: SystemRandomNumberGenerator()) { key, values in
                String(format: L(key), arguments: values)
            }
            return maker.questions(for: kind, count: kind.questionCount(difficulty))
        }.value
        guard !questions.isEmpty else {
            hasNoQuestions = true
            return
        }
        started = .now
        game = GameSession(
            kind: kind, difficulty: difficulty, questions: questions,
            bonusPercent: XPBonus.percent(xp: player.progress.xp, tier: entitlements.tier)
        )
    }

    private func pick(_ option: String?) {
        guard var game, outcome == nil, !isOver, let question = game.current else { return }
        let xp = player.update { game.answer(option, progress: &$0, tier: entitlements.tier) }
        self.game = game
        withAnimation(.snappy) { outcome = Outcome(picked: option, isCorrect: option == question.answer, xp: xp) }
        Task {
            try? await Task.sleep(for: Self.pause)
            guard !isOver else { return }
            if game.isFinished || !player.progress.canPlay(entitlements.tier) {
                finish()
            } else {
                started = .now
                outcome = nil
                index += 1
            }
        }
    }

    private func finish() {
        guard var game, !isOver else { return }
        isLeaving = false
        player.update { game.finish(progress: &$0) }
        self.game = game
        if game.isFinished { Usage.count(.games) }
        if game.isPerfect { Usage.count(.perfectGames) }
        withAnimation { isOver = true }
    }
}

/// What the game gave, and every question with its answer.
private struct ResultsView: View {
    let game: GameSession
    let close: () -> Void

    private var questionXP: Int { game.answers.filter(\.isCorrect).reduce(0) { $0 + game.xp(for: $1.question) } }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(spacing: 6) {
                        Text(L("score_summary", game.correctCount, game.questions.count)).font(.largeTitle.bold())
                        Text(L(
                            "total_xp_with_multiplier", game.earnedXP, game.difficulty.title,
                            game.difficulty.multiplier.formatted(.number.precision(.fractionLength(1)))
                        ))
                        .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    ForEach(breakdown, id: \.self) { Text($0) }
                }
                ForEach(game.answers) { entry(of: $0) }
            }
            .navigationTitle(L(game.kind.isExam ? "exam_results" : "game_results"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L("ok"), action: close)
                }
            }
        }
    }

    private var breakdown: [String] {
        var rows = [L("questions_correct_xp", questionXP)]
        var plain = questionXP
        if game.isFinished {
            rows.append(L("finished_game_xp", GameCatalog.completionXP))
            plain += GameCatalog.completionXP
            if game.isPerfect {
                rows.append(L("perfect_all_correct_xp", GameCatalog.perfectXP))
                plain += GameCatalog.perfectXP
            }
            if game.kind.isExam {
                rows.append(L("exam_finished_xp", game.examXP))
                plain += game.examXP
            }
        }
        // The total has what the levels' bonus added, and the rows above are without it.
        if game.earnedXP > plain { rows.append("\(L("xp_bonus", game.bonusPercent)): \(game.earnedXP - plain)") }
        let lost = (game.answers.count - game.correctCount) * game.difficulty.livesLost
        if lost > 0 { rows.append(L("lives_lost_detail", lost, game.difficulty.livesLost)) }
        return rows
    }

    private func entry(of answer: GameSession.Answer) -> some View {
        Section {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: "\(answer.id + 1). \(answer.question.text)").font(.headline)
                    Text(L("your_answer", answer.picked ?? L("answer_timeout"))).foregroundStyle(answer.isCorrect ? .green : .red)
                    if answer.isCorrect {
                        Text(L("question_xp_detail", game.xp(for: answer.question))).font(.caption).foregroundStyle(.secondary)
                    } else {
                        Text(L("correct_answer", answer.question.answer))
                    }
                }
                Spacer()
                Image(systemName: answer.isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .foregroundStyle(answer.isCorrect ? .green : .red)
                    .accessibilityHidden(true)
            }
        }
        .listSectionSpacing(10)
    }
}
