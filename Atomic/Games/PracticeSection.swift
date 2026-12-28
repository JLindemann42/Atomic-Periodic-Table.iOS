import AtomicCore
import SwiftUI

/// The game to open over Learn.
@MainActor @Observable
final class GameLauncher {
    var kind: GameSession.Kind?
}

private struct GameItem: Identifiable {
    let kind: GameSession.Kind
    var id: String { kind.key }
}

extension View {
    /// Shows the games that `launcher` is asked for, and says so when one of them led to a new level.
    func playing(_ launcher: GameLauncher) -> some View { modifier(GamePresenter(launcher: launcher)) }
}

private struct GamePresenter: ViewModifier {
    @Bindable var launcher: GameLauncher
    @Environment(Player.self) private var player
    @State private var levelBefore: Int?
    @State private var reached: Int?

    func body(content: Content) -> some View {
        content
            .fullScreenCover(item: Binding { launcher.kind.map(GameItem.init) } set: { launcher.kind = $0?.kind }) {
                if let before = levelBefore, player.progress.level > before { reached = player.progress.level }
                levelBefore = nil
            } content: { game in
                WithElements { QuizView(kind: game.kind, table: $0) }.onAppear { levelBefore = player.progress.level }
            }
            .alert(L("level_up_title"), isPresented: Binding { reached != nil } set: { if !$0 { reached = nil } }) {
                Button(L("ok")) {}
            } message: {
                Text(L("level_up_message", reached ?? 0))
            }
    }
}

/// The flashcards: the level, the games by the level that unlocks them, and the exams between them.
struct PracticeSection: View {
    @Environment(Player.self) private var player
    @Environment(Entitlements.self) private var entitlements
    @Environment(GameLauncher.self) private var games
    @Environment(AppModel.self) private var model
    @Environment(\.pageWidth) private var width
    @AppStorage(SettingsKey.announcedBonus) private var announcedBonus = 0
    @State private var newBonus: Int?

    var body: some View {
        if width.hasTwoParts {
            // How the user is doing stays beside the games.
            HStack(alignment: .top, spacing: 20) {
                VStack(alignment: .leading, spacing: 16) {
                    status
                    nextGame
                    if !entitlements.hasProPlus { proPlusCard }
                }
                .frame(width: min(width.points * 0.42, 400))
                VStack(alignment: .leading, spacing: 16) {
                    gamesHeading
                    boxes
                }
            }
        } else {
            status
            gamesHeading
            nextGame
            boxes
            if !entitlements.hasProPlus { proPlusCard }
        }
    }

    private var status: some View {
        // Every second, for the time left until there are more lives.
        TimelineView(.periodic(from: .now, by: 1)) { time in
            VStack(alignment: .leading, spacing: 16) {
                LevelCard()
                HStack {
                    NavigationLink(value: Route.account) {
                        Label { Text(L("user_achievements")) } icon: { Icon("ic_achievements", size: 20) }
                    }
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    Spacer()
                    LivesButton(now: time.date)
                }
                if !canPlay { Text(outOfLives(at: time.date)).font(.subheadline).foregroundStyle(.red) }
            }
            .onChange(of: time.date) { player.update { $0.refillLives(entitlements.tier) } }
        }
    }

    private var boxes: some View {
        ForEach(GameCatalog.boxes) { box in
            LevelBoxCard(box: box, play: play)
            if let exam = GameCatalog.exam(after: box) { ExamCard(exam: exam) { play(.exam(exam), needsProPlus: true) } }
        }
    }

    private var canPlay: Bool { player.progress.canPlay(entitlements.tier) }

    private func play(_ kind: GameSession.Kind, needsProPlus: Bool) {
        if needsProPlus && !entitlements.hasProPlus { model.showPro() } else if canPlay { games.kind = kind }
    }

    private func outOfLives(at now: Date) -> String {
        let left = max(0, Int((player.progress.nextRefill(entitlements.tier) ?? now).timeIntervalSince(now)))
        return L("out_of_lives_minutes", left / 60, left % 60)
    }

    private var gamesHeading: some View {
        HStack {
            Text(L("learn_games")).font(.title2.bold()).accessibilityAddTraits(.isHeader)
            Spacer()
            Picker(L("flashcards_difficulty_title"), selection: Binding { player.difficulty } set: { player.difficulty = $0 }) {
                ForEach(GameDifficulty.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(maxWidth: 230)
        }
        .padding(.top, 8)
        .onAppear(perform: announceBonus)
        .alert(L("xp_bonus_unlocked", newBonus ?? 0), isPresented: Binding { newBonus != nil } set: { if !$0 { newBonus = nil } }) {
            Button(L("ok")) {}
        }
    }

    /// Says once that a level's bonus was unlocked.
    private func announceBonus() {
        guard entitlements.hasProPlus, let bonus = XPBonus.levels.last(where: { $0 <= player.progress.level }),
              bonus > announcedBonus else { return }
        announcedBonus = bonus
        newBonus = bonus
    }

    private var nextGame: some View {
        let next = player.progress.nextGame(entitlements.tier)
        return VStack(spacing: 10) {
            GameTile(
                title: L(player.progress.played[next.key] == nil ? "learn_tile_next_game" : "learn_tile_play_again"),
                detail: label(next.titleKey)
            ) { play(.category(next), needsProPlus: next.needsProPlus) }
            Button {
                let unlocked = GameCatalog.unlocked(level: player.progress.level, tier: entitlements.tier)
                if let game = unlocked.randomElement() { play(.category(game), needsProPlus: false) }
            } label: {
                Label { Text(L("learn_shuffle_game")) } icon: { Icon("ic_random", size: 20) }.frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
        }
        // The tile would otherwise take all the height there is.
        .fixedSize(horizontal: false, vertical: true)
        .disabled(!canPlay)
        .opacity(canPlay ? 1 : 0.5)
    }

    private var proPlusCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L("unlock_all_flashcards")).font(.title3.bold())
            Text(L("upgrade_pro_plus_description")).font(.subheadline)
            Button(L("upgrade_to_pro_plus")) { model.showPro() }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .learnCard(LearnTint.violet.colour)
    }
}

extension GameDifficulty {
    var title: String {
        switch self {
        case .easy: L("easy")
        case .medium: L("medium")
        case .hard: L("hard")
        }
    }
}

/// The level, the way to the next bonus, and what has been played.
private struct LevelCard: View {
    @Environment(Player.self) private var player
    @Environment(Entitlements.self) private var entitlements

    var body: some View {
        let progress = player.progress
        let part = progress.levelProgress
        let bonus = XPBonus.percent(xp: progress.xp, tier: entitlements.tier)
        VStack(spacing: 16) {
            HStack(spacing: 18) {
                ProgressRing(share: Double(part.earned) / Double(max(part.needed, 1)), size: 92) {
                    VStack(spacing: 0) {
                        Text(L("flashcards_level")).font(.caption2)
                        Text(progress.level, format: .number).font(.title.bold())
                    }
                }
                VStack(alignment: .leading, spacing: 10) {
                    Text(L("learn_xp_to_next_level", part.needed - part.earned, progress.level + 1)).font(.headline)
                    if let track = BonusTrack(xp: progress.xp) {
                        BonusTrackView(track: track)
                        Text(L(entitlements.hasProPlus ? "learn_next_bonus" : "learn_next_bonus_pro_plus", track.bonusLevel))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    if bonus > 0 { Text(L("xp_bonus", bonus)).font(.caption.bold()).foregroundStyle(Color.accentColor) }
                }
            }
            Divider()
            HStack(alignment: .top) {
                figure(progress.xp.formatted(), "flashcards_total_xp")
                figure(progress.gamesCompleted.formatted(), "flashcards_total_games")
                figure(plural("learn_streak_days", progress.streak()), "learn_streak_label")
            }
        }
        .learnCard()
    }

    private func figure(_ value: String, _ titleKey: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.title3.bold())
            Text(L(titleKey)).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// The levels up to the next one that gives a bonus, which has a gift.
private struct BonusTrackView: View {
    let track: BonusTrack

    var body: some View {
        HStack(spacing: 0) {
            ForEach(track.stops.indices, id: \.self) { index in
                let isReached = track.position >= Double(index)
                if index > 0 {
                    let share = min(max(track.position - Double(index - 1), 0), 1)
                    Rectangle().fill(.quaternary).frame(height: 5).overlay(alignment: .leading) {
                        GeometryReader { space in
                            Rectangle().fill(Color.accentColor).frame(width: space.size.width * share)
                        }
                    }
                }
                Group {
                    if index == track.stops.count - 1 {
                        Icon("ic_gift", size: 16, relativeTo: .caption)
                    } else {
                        Text(track.stops[index], format: .number).font(.caption2.bold()).minimumScaleFactor(0.6)
                    }
                }
                .frame(width: 26, height: 26)
                .foregroundStyle(isReached ? Color.onAccent : .primary)
                .background(isReached ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.quaternary), in: .circle)
            }
        }
        .accessibilityHidden(true)
    }
}

/// The lives that are left. Pressed, it tells when there are more.
private struct LivesButton: View {
    let now: Date
    @Environment(Player.self) private var player
    @Environment(Entitlements.self) private var entitlements
    @State private var isShown = false

    private var info: String {
        guard let next = player.progress.nextRefill(entitlements.tier) else {
            return L("lives_label", player.progress.lives(entitlements.tier).map { "\($0)" } ?? "∞")
        }
        let left = max(0, Int(next.timeIntervalSince(now)))
        return L("next_life_in_detail", left / 60, left % 60, plural("next_life_gain", PlayerProgress.refillAmount))
    }

    var body: some View {
        Button { isShown = true } label: {
            HStack(spacing: 6) {
                Image(systemName: "heart.fill").foregroundStyle(.red)
                Text(player.progress.lives(entitlements.tier).map { $0.formatted() } ?? "∞").bold()
            }
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .accessibilityLabel(L("lives_label", player.progress.lives(entitlements.tier).map { "\($0)" } ?? "∞"))
        .popover(isPresented: $isShown) {
            Text(info).font(.subheadline).padding().presentationCompactAdaptation(.popover)
        }
    }
}

private struct ProPlusBadge: View {
    var body: some View {
        Text(L("pro_plus_badge"))
            .font(.caption2.bold())
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .foregroundStyle(.white)
            .background(.orange, in: .capsule)
    }
}

/// The games that a level unlocks, and what else reaching it gives.
private struct LevelBoxCard: View {
    let box: LevelBox
    let play: (GameSession.Kind, Bool) -> Void
    @Environment(Player.self) private var player
    @Environment(Entitlements.self) private var entitlements

    init(box: LevelBox, play: @escaping (GameSession.Kind, _ needsProPlus: Bool) -> Void) {
        self.box = box
        self.play = play
    }

    var body: some View {
        let isUnlocked = player.progress.level >= box.levels.lowerBound
        let canPlay = player.progress.canPlay(entitlements.tier)
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Label {
                    Text(L("level_range_format", box.levels.lowerBound))
                } icon: {
                    Icon(isUnlocked ? "ic_lock_open" : "ic_lock", size: 20)
                }
                .font(.headline)
                Spacer()
                if let bonus = XPBonus.levels.first(where: box.levels.contains) { reward(at: bonus) }
            }
            .padding(.bottom, 6)
            ForEach(box.categories) { category in
                let isMissingProPlus = category.needsProPlus && !entitlements.hasProPlus
                let isEnabled = isUnlocked && (isMissingProPlus || canPlay)
                if category != box.categories.first { Divider() }
                Button { play(.category(category), category.needsProPlus) } label: {
                    HStack {
                        Text(label(category.titleKey)).multilineTextAlignment(.leading)
                        Spacer()
                        if category.needsProPlus { ProPlusBadge() }
                        Icon("ic_continue", size: 20).foregroundStyle(Color.accentColor)
                    }
                    .padding(.vertical, 9)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .disabled(!isEnabled)
                .opacity(isEnabled && !isMissingProPlus ? 1 : 0.5)
            }
        }
        .learnCard()
        .opacity(isUnlocked ? 1 : 0.5)
    }

    @ViewBuilder private func reward(at level: Int) -> some View {
        let isEarned = entitlements.hasProPlus && player.progress.level >= level
        if !entitlements.hasProPlus { ProPlusBadge() }
        Label {
            Text(L("xp_reward_badge", XPBonus.step))
        } icon: {
            Icon(isEarned ? "ic_check" : "ic_gift", size: 14, relativeTo: .caption)
        }
        .font(.caption.bold())
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(LearnTint.violet.colour, in: .capsule)
    }
}

/// A test on everything up to its level.
private struct ExamCard: View {
    let exam: GameExam
    let start: () -> Void
    @Environment(Player.self) private var player
    @Environment(Entitlements.self) private var entitlements

    private var score: String {
        guard let best = player.progress.examScores[exam.key] else { return L("exam_not_taken") }
        return L(best >= GameCatalog.examPassPercent ? "exam_passed" : "exam_best_score", best)
    }

    var body: some View {
        let isUnlocked = player.progress.level >= exam.unlockLevel
        let isPlayable = isUnlocked && entitlements.hasProPlus && player.progress.canPlay(entitlements.tier)
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                Icon("ic_achievements", size: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L("exam_test_title")).font(.headline)
                    Text(L("exam_test_subtitle", 0, exam.topLevel)).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                ProPlusBadge()
            }
            Button(action: start) {
                HStack {
                    if !(isUnlocked && entitlements.hasProPlus) { Icon("ic_lock", size: 18) }
                    Text(
                        !isUnlocked ? L("exam_locked", exam.unlockLevel)
                            : entitlements.hasProPlus ? L("exam_start") : L("exam_pro_locked")
                    )
                    .bold()
                    Spacer()
                    Icon("ic_continue", size: 20)
                }
                .padding(12)
                .background(.background.opacity(0.6), in: .rect(cornerRadius: 12))
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .disabled(!isUnlocked || (entitlements.hasProPlus && !isPlayable))
            .opacity(isPlayable ? 1 : 0.6)
            Text(score).font(.caption).foregroundStyle(.secondary)
        }
        .learnCard(LearnTint.blue.colour)
        .opacity(isUnlocked ? 1 : 0.5)
    }
}
