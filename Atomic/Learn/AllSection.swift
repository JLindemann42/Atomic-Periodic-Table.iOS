import AtomicCore
import SwiftUI

/// Learn at a glance: the subjects, what to pick up today, how far the user is, the games, and what to read next.
struct AllSection: View {
    @Binding var showsAllSubjects: Bool
    let show: (LearnSectionTab, LearnShelf?) -> Void
    @Environment(LearnStore.self) private var store
    @Environment(\.pageWidth) private var width

    private var subject: LearnSubject? { store.content.currentSubject(store.reading) }

    var body: some View {
        SubjectBand(hasHeadline: true, showsAll: $showsAllSubjects, selection: .none) { show(.guides, $0.map(LearnShelf.subject)) }
        ContentStatus(isEmpty: store.content.entries.isEmpty)
        if width.hasTwoParts {
            HStack(alignment: .top, spacing: 16) {
                VStack(spacing: 16) { reading }
                FlashcardsCard { show(.practice, nil) }
            }
        } else {
            reading
            FlashcardsCard { show(.practice, nil) }
        }
        if let subject {
            let part = store.content.progress(of: subject, store.reading)
            ShelfHeading(title: subject.title, detail: L("learn_level_read", part.finished, part.total)) {
                show(.guides, .subject(subject))
            }
            CoverShelf(entries: store.content.shelf(subject, count: 5, store.reading))
        }
        if !store.content.topics.isEmpty {
            ShelfHeading(title: L("learn_topics")) { show(.guides, nil) }
            topics
        }
        if !store.content.articles.isEmpty {
            ShelfHeading(title: L("learn_new_articles")) { show(.articles, nil) }
            VStack(spacing: 0) {
                let newest = store.content.articles.prefix(5)
                ForEach(newest) { article in
                    if article.id != newest.first?.id { Divider() }
                    NewsRow(entry: article)
                }
            }
            .padding(.horizontal, 16)
            .background(LearnTint.peach.colour, in: .rect(cornerRadius: 20))
        }
    }

    @ViewBuilder private var reading: some View {
        if let entry = store.reading.inProgress(in: store.content)
            ?? subject.flatMap({ store.content.shelf($0, count: 1, store.reading).first }) {
            TodayCard(entry: entry)
        }
        if !store.content.guides.isEmpty { GuideProgressCard { show(.guides, .subject($0)) } }
    }

    private var topics: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 10)], spacing: 10) {
            ForEach(store.content.topics.prefix(12), id: \.self) { topic in
                Button { show(.guides, .topic(topic)) } label: {
                    HStack(spacing: 10) {
                        LetterTile(text: LearnEntry.tile(for: topic), tint: .of(topic), size: 36)
                        Text(topic).font(.subheadline.weight(.medium)).lineLimit(1)
                    }
                    .learnCard(padding: 8)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

private struct TodayCard: View {
    let entry: LearnEntry
    @Environment(LearnStore.self) private var store

    var body: some View {
        let percent = store.reading.percent(entry)
        NavigationLink(value: Route.entry(entry.id)) {
            VStack(alignment: .leading, spacing: 12) {
                Text(L("learn_today")).font(.title3.bold())
                HStack(spacing: 12) {
                    EntryTile(entry: entry)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(entry.title).font(.headline).lineLimit(2)
                        Text(
                            percent > 0
                                ? L("learn_continue_reading", store.reading.section(entry.id) + 1, entry.sections.count)
                                : L("learn_start_reading", entry.minutes)
                        )
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        if percent > 0 { ProgressLine(share: Double(percent) / 100) }
                    }
                    .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                    Icon("ic_continue").foregroundStyle(Color.accentColor)
                }
            }
            .learnCard()
        }
        .buttonStyle(.plain)
    }
}

/// How far through the guides the user is, and on request, by subject and by level.
private struct GuideProgressCard: View {
    let open: (LearnSubject) -> Void
    @Environment(LearnStore.self) private var store
    @State private var isOpen = false

    var body: some View {
        let overall = store.content.progress(store.reading)
        let left = overall.total - overall.finished
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 16) {
                ProgressRing(share: Double(overall.percent) / 100) {
                    Text(L("learn_progress_percent", overall.percent)).font(.subheadline.bold())
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(L("learn_guide_progress_title")).font(.title3.bold())
                    Text(String.localizedStringWithFormat(L("learn_guides_finished"), overall.finished, overall.total))
                        .font(.subheadline)
                    Text(
                        left == 0 ? L("learn_progress_done")
                            : overall.percent == 0 ? L("learn_progress_start") : plural("learn_guides_left", left)
                    )
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                }
            }
            if isOpen { breakdown }
            Button(L(isOpen ? "learn_hide_breakdown" : "learn_show_breakdown")) { withAnimation { isOpen.toggle() } }
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .learnCard()
    }

    @ViewBuilder private var breakdown: some View {
        Text(L("learn_by_subject")).font(.headline)
        ForEach(LearnSubject.allCases) { subject in
            let part = store.content.progress(of: subject, store.reading)
            if part.total > 0 {
                Button { open(subject) } label: { row(subject.title, part) }.buttonStyle(.plain)
            }
        }
        // Guides that are all without a level have nothing to tell here.
        if store.content.guides.contains(where: { $0.level != nil }) {
            Text(L("learn_by_level")).font(.headline)
            ForEach(LearnLevel.allCases.map(Optional.some) + [nil], id: \.self) { level in
                let part = store.content.progress(of: level, store.reading)
                if part.total > 0 { row(level?.title ?? L("learn_level_none"), part) }
            }
        }
    }

    private func row(_ title: String, _ part: GuideProgress) -> some View {
        VStack(spacing: 5) {
            HStack {
                Text(title)
                Spacer()
                Text(L("learn_progress_row_count", part.finished, part.total)).foregroundStyle(.secondary)
            }
            .font(.subheadline)
            ProgressLine(share: Double(part.percent) / 100)
        }
        .contentShape(.rect)
    }
}

/// The games at a glance. The card leads to the Flashcards section.
private struct FlashcardsCard: View {
    let openPractice: () -> Void
    @Environment(Player.self) private var player
    @Environment(Entitlements.self) private var entitlements
    @Environment(GameLauncher.self) private var games

    private var detail: String {
        let bonus = XPBonus.percent(xp: player.progress.xp, tier: entitlements.tier)
        return [
            plural("learn_games_played", player.progress.gamesCompleted),
            bonus > 0 ? L("learn_bonus_xp", bonus) : nil,
            BonusTrack(xp: player.progress.xp).map {
                L(entitlements.hasProPlus ? "learn_next_bonus" : "learn_next_bonus_pro_plus", $0.bonusLevel)
            },
        ].compactMap { $0 }.joined(separator: " · ")
    }

    var body: some View {
        let progress = player.progress
        let part = progress.levelProgress
        let next = progress.nextGame(entitlements.tier)
        VStack(alignment: .leading, spacing: 14) {
            Button(action: openPractice) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 14) {
                        VStack(spacing: 0) {
                            Text(L("learn_lvl")).font(.caption2.bold())
                            Text(progress.level, format: .number).font(.title2.bold())
                        }
                        .frame(width: 56, height: 56)
                        .foregroundStyle(Color.onAccent)
                        .background(Color.accentColor, in: .rect(cornerRadius: 16))
                        VStack(alignment: .leading, spacing: 3) {
                            HStack {
                                Text(L("flashcards_title")).font(.title3.bold())
                                Spacer()
                                let days = progress.streak()
                                if days > 0 { StreakBadge(days: days) }
                            }
                            Text(L("learn_xp_of", part.earned, part.needed)).font(.subheadline)
                        }
                    }
                    ProgressLine(share: Double(part.earned) / Double(max(part.needed, 1)))
                    Text(detail).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.leading)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            HStack(spacing: 10) {
                GameTile(
                    title: L(progress.played[next.key] == nil ? "learn_tile_next_game" : "learn_tile_play_again"),
                    detail: label(next.titleKey)
                ) { play(.category(next)) }
                Button { shuffle() } label: {
                    VStack(spacing: 4) {
                        Icon("ic_random")
                        Text(L("learn_tile_shuffle_label")).font(.caption.weight(.medium))
                    }
                    .padding(12)
                    .frame(maxHeight: .infinity)
                    .background(.quaternary.opacity(0.6), in: .rect(cornerRadius: 14))
                }
                .buttonStyle(.plain)
            }
            .fixedSize(horizontal: false, vertical: true)
            Button(L("learn_all_games"), action: openPractice)
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .learnCard()
    }

    /// Without lives the Flashcards section says when there are new ones.
    private func play(_ kind: GameSession.Kind) {
        if player.progress.canPlay(entitlements.tier) { games.kind = kind } else { openPractice() }
    }

    private func shuffle() {
        if let game = GameCatalog.unlocked(level: player.progress.level, tier: entitlements.tier).randomElement() {
            play(.category(game))
        }
    }
}

struct StreakBadge: View {
    let days: Int

    var body: some View {
        Text(L("learn_streak", days))
            .font(.caption.bold())
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(LearnTint.peach.colour, in: .capsule)
    }
}

/// A game that is suggested.
struct GameTile: View {
    let title: String
    let detail: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.caption).foregroundStyle(.secondary)
                Text(detail).font(.headline).multilineTextAlignment(.leading)
            }
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(LearnTint.mint.colour, in: .rect(cornerRadius: 14))
        }
        .buttonStyle(.plain)
    }
}

/// An article as the homepage lists its news: the day and the reading time, then the title.
private struct NewsRow: View {
    let entry: LearnEntry

    var body: some View {
        NavigationLink(value: Route.entry(entry.id)) {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(entry.day)
                    Spacer()
                    Text(L("learn_min_read", entry.minutes))
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                Text(entry.title).font(.headline).multilineTextAlignment(.leading)
            }
            .padding(.vertical, 14)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}
