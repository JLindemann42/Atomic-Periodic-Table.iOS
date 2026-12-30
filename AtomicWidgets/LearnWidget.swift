import AtomicCore
import SwiftUI
import WidgetKit

struct StreakEntry: TimelineEntry {
    let date: Date
    let progress: PlayerProgress
    let tier: Tier
    let guides: [WidgetSnapshot.Guide]

    var streak: Int { progress.streak(at: date) }
    var hasPlayed: Bool { progress.hasPlayed(on: date) }
}

struct StreakProvider: TimelineProvider {
    func placeholder(in context: Context) -> StreakEntry {
        StreakEntry(date: .now, progress: PlayerProgress(), tier: .free, guides: [])
    }

    func getSnapshot(in context: Context, completion: @escaping (StreakEntry) -> Void) {
        completion(Self.entries([.now])[0])
    }

    /// The days that come are known: the streak goes on to its end until something is played.
    func getTimeline(in context: Context, completion: @escaping (Timeline<StreakEntry>) -> Void) {
        completion(Timeline(entries: Self.entries(DailyProvider.dates), policy: .atEnd))
    }

    private static func entries(_ dates: [Date]) -> [StreakEntry] {
        let snapshot = WidgetStore.snapshot ?? WidgetSnapshot()
        let progress = snapshot.progress(with: WidgetStore.deck)
        return dates.map { StreakEntry(date: $0, progress: progress, tier: snapshot.tier, guides: snapshot.guides) }
    }
}

/// The streak with the week it runs through, and the games to play next. A large one also has the guides to go on with, and a
/// small one the streak alone.
struct LearnWidget: Widget {
    static let kind = "Learn"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: StreakProvider()) { LearnWidgetView(entry: $0) }
            .configurationDisplayName(L("learn_title"))
            .description(L("widget_learn_description"))
            .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
            // The buttons have the widget's edge for themselves.
            .contentMarginsDisabled()
    }
}

private struct LearnWidgetView: View {
    let entry: StreakEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var mode

    private var games: [GameCategory] { entry.progress.nextGames(entry.tier, count: 4) }
    /// What the Play button and the small widget start.
    private var play: WidgetLink { games.first.map { .game($0.key) } ?? .games }

    var body: some View {
        Group {
            switch family {
            case .systemSmall: small
            case .systemLarge: large
            default: medium
            }
        }
        .padding(PlayStyle.padding)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .widgetURL(family == .systemSmall ? play.url : WidgetLink.learn.url)
        .containerBackground(PlayStyle.background, for: .widget)
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: 2) {
            drawing("ic_flashcards", size: 26)
                .frame(width: 48, height: 48)
                .foregroundStyle(mode == .fullColor ? Color.onAccent : .primary)
                .surface(.accentColor, in: .circle)
            Spacer(minLength: 4)
            Text(entry.streak > 0 ? plural("widget_streak_days", entry.streak) : L("widget_streak_start"))
                .font(.title3.bold())
                .lineLimit(2)
                .minimumScaleFactor(0.7)
            Text(L(entry.hasPlayed ? "widget_streak_done" : "widget_tap_to_play"))
                .font(.footnote)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    /// Without the games, and then the week, when the text is large or the widget low.
    private var medium: some View {
        ViewThatFits(in: .vertical) {
            VStack(spacing: 8) {
                heading
                week
                row(games.prefix(2))
            }
            VStack(spacing: 10) {
                heading
                week
            }
            heading
        }
    }

    private var large: some View {
        VStack(spacing: 12) {
            heading
            week
            row(games.prefix(2))
            if entry.guides.isEmpty {
                row(games.dropFirst(2))
            } else {
                ForEach(entry.guides, content: guide)
            }
            Spacer(minLength: 0)
        }
    }

    private var heading: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(entry.streak > 0 ? plural("widget_streak_title", entry.streak) : L("widget_streak_start"))
                    .font(.title3.bold())
                Text(detail).font(.footnote)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            Link(destination: play.url) { WidgetPill(text: L("widget_play"), icon: "ic_flashcards") }
        }
    }

    private var detail: String {
        if entry.hasPlayed { return L("widget_streak_done") }
        return entry.streak > 0 ? L("widget_streak_next", entry.streak + 1) : L("widget_tap_to_play")
    }

    // MARK: The week

    private var week: some View {
        HStack(spacing: 0) {
            ForEach((0...5).reversed(), id: \.self) { daysAgo in
                VStack(spacing: 2) {
                    circle(daysAgo)
                    Text(name(daysAgo)).font(.caption2.bold()).lineLimit(1).minimumScaleFactor(0.7)
                }
                .frame(maxWidth: .infinity)
            }
        }
        // The heading says it.
        .accessibilityHidden(true)
    }

    private func name(_ daysAgo: Int) -> String {
        guard daysAgo > 0, let day = Calendar.current.date(byAdding: .day, value: -daysAgo, to: entry.date) else {
            return L("widget_today")
        }
        return day.formatted(.dateTime.weekday(.abbreviated))
    }

    @ViewBuilder private func circle(_ daysAgo: Int) -> some View {
        let size: CGFloat = 20
        if entry.progress.isInStreak(daysAgo: daysAgo, at: entry.date) {
            // Its tick is a hole, so it is seen in every mode.
            Image(systemName: "checkmark.circle.fill")
                .resizable()
                .frame(width: size, height: size)
                .foregroundStyle(Color.accentColor)
                .widgetAccentable()
        } else {
            Circle()
                .strokeBorder(Color.accentColor, style: StrokeStyle(lineWidth: 1.5, dash: daysAgo == 0 ? [3, 3] : []))
                .frame(width: size, height: size)
                .opacity(daysAgo == 0 ? 1 : 0.35)
        }
    }

    // MARK: What to do

    private func row(_ games: ArraySlice<GameCategory>) -> some View {
        HStack(spacing: 8) {
            ForEach(games) { game in
                Link(destination: WidgetLink.game(game.key).url) {
                    Text(label(game.titleKey))
                        .font(.footnote.bold())
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .padding(.horizontal, 8)
                        .frame(maxWidth: .infinity, minHeight: 34)
                        .surface(PlayStyle.button, in: .rect(cornerRadius: 14))
                }
            }
        }
    }

    private func guide(_ guide: WidgetSnapshot.Guide) -> some View {
        Link(destination: WidgetLink.entry(guide.id).url) {
            HStack(spacing: 8) {
                Text(guide.title).font(.footnote.weight(.semibold)).frame(maxWidth: .infinity, alignment: .leading)
                Text((1..<100).contains(guide.percent)
                    ? L("learn_progress_percent", guide.percent) : L("learn_min_read", guide.minutes))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize()
            }
            .lineLimit(1)
            .padding(.horizontal, 12)
            .frame(minHeight: 34)
            .surface(PlayStyle.button, in: .rect(cornerRadius: 14))
        }
    }
}
