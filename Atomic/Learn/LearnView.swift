import AtomicCore
import SwiftUI

/// Learn's sections, in Android's order.
enum LearnSectionTab: CaseIterable, Identifiable {
    case all, practice, guides, articles

    var id: Self { self }

    var title: String {
        switch self {
        case .all: L("learn_tab_all")
        case .practice: L("flashcards_title")
        case .guides: L("guide_title")
        case .articles: L("articles_title")
        }
    }
}

/// The guides that take the Guides section's place when a subject or a topic is chosen.
enum LearnShelf: Hashable {
    case subject(LearnSubject), topic(String)
}

struct LearnView: View {
    @Environment(LearnStore.self) private var store
    @Environment(AppModel.self) private var model
    @Environment(Player.self) private var player
    @Environment(Entitlements.self) private var entitlements
    @State private var tab = LearnSectionTab.all
    @State private var shelf: LearnShelf?
    @State private var query = ""
    @State private var showsAllSubjects = false
    @State private var games = GameLauncher()

    private static let widest: CGFloat = 1240

    private var isSearching: Bool { tab != .practice && !query.allSatisfy(\.isWhitespace) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if tab != .practice { SearchBox(query: $query) }
                if isSearching {
                    results
                } else {
                    switch tab {
                    case .all: AllSection(showsAllSubjects: $showsAllSubjects, show: show)
                    case .practice: PracticeSection()
                    case .guides: GuidesSection(shelf: $shelf)
                    case .articles: articles
                    }
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
            .frame(maxWidth: Self.widest)
            .frame(maxWidth: .infinity)
        }
        // Each section starts at its top.
        .id([AnyHashable(tab), AnyHashable(shelf)])
        .background(Color(platform: .systemGroupedBackground))
        .scrollDismissesKeyboard(.immediately)
        .refreshable { await store.load(isForced: true) }
        .floatingButtons { AskAtomicButton(place: ChatPlace(screen: "games")) }
        .topBar {
            ChipBar {
                ForEach(LearnSectionTab.allCases) { option in
                    Button(option.title) { show(option) }
                        .buttonStyle(ChipStyle(isSelected: tab == option))
                        .accessibilityAddTraits(tab == option ? .isSelected : [])
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
            .frame(maxWidth: Self.widest)
            .frame(maxWidth: .infinity)
        }
        .task { await store.load() }
        .onChange(of: model.wantsGames, initial: true) {
            guard model.wantsGames else { return }
            model.wantsGames = false
            show(.practice)
        }
        .onChange(of: model.wantedGame, initial: true) {
            guard let key = model.wantedGame else { return }
            model.wantedGame = nil
            start(key)
        }
        .environment(games)
        .playing(games)
    }

    /// Starts a game that a widget asks for. Practice is behind it, and says when there are more lives if none are left.
    private func start(_ key: String) {
        // One that is being played goes on.
        guard games.kind == nil else { return }
        show(.practice)
        let tier = entitlements.tier
        player.update { $0.refillLives(tier) }
        let unlocked = GameCatalog.unlocked(level: player.progress.level, tier: tier)
        if player.progress.canPlay(tier), let game = unlocked.first(where: { $0.key == key }) { games.kind = .category(game) }
    }

    private func show(_ tab: LearnSectionTab, _ shelf: LearnShelf? = nil) {
        self.tab = tab
        self.shelf = shelf
        query = ""
    }

    @ViewBuilder private var results: some View {
        let found = store.content.search(query)
        Text(L("learn_results")).font(.title2.bold())
        if found.isEmpty { Text(L("learn_no_results")).foregroundStyle(.secondary) }
        ForEach(found) { EntryRow(entry: $0) }
    }

    @ViewBuilder private var articles: some View {
        ContentStatus(isEmpty: store.content.articles.isEmpty)
        CoverGrid(entries: store.content.articles)
    }
}

private struct SearchBox: View {
    @Binding var query: String

    var body: some View {
        HStack(spacing: 8) {
            Icon("ic_search", size: 20).foregroundStyle(.secondary)
            TextField(L("search_guides_and_articles"), text: $query)
                // The row around it is the field; a Mac would draw another in it.
                .textFieldStyle(.plain)
                .autocorrectionDisabled()
                .submitLabel(.search)
            if !query.isEmpty {
                Button { query = "" } label: { Icon("ic_close", size: 20).foregroundStyle(.secondary) }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L("learn_clear_search"))
            }
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 44)
        .background(Color(platform: .secondarySystemGroupedBackground), in: .capsule)
    }
}

/// Why there is nothing to read.
struct ContentStatus: View {
    let isEmpty: Bool
    @Environment(LearnStore.self) private var store
    @AppStorage(SettingsKey.offline) private var isOffline = false

    var body: some View {
        if isEmpty {
            Group {
                if store.isLoading {
                    HStack(spacing: 10) {
                        ProgressView()
                        Text(L("learn_content_loading"))
                    }
                } else if isOffline {
                    Text(L("offline_mode_on")).multilineTextAlignment(.center)
                } else if store.hasFailed {
                    Button(L("learn_content_failed")) { Task { await store.load(isForced: true) } }
                } else {
                    Text(L("learn_content_empty"))
                }
            }
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 32)
        }
    }
}

/// A heading, with what leads to the rest at its end.
struct ShelfHeading: View {
    let title: String
    var detail: String?
    var seeAll: (() -> Void)?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(.title2.bold()).accessibilityAddTraits(.isHeader)
            if let detail { Text(detail).font(.subheadline).foregroundStyle(.secondary) }
            Spacer()
            if let seeAll {
                Button(L("learn_see_all"), action: seeAll)
                    .font(.subheadline.weight(.semibold))
                    .accessibilityLabel("\(L("learn_see_all")), \(title)")
            }
        }
        .padding(.top, 8)
    }
}

/// The subjects with their guides, on the website's mint band. With its headline, on All, it has the subject to go on
/// with on top, two tiles wide, and the next four under it until all are asked for. Without, it has a tile for
/// every guide and all the subjects, and the one that is shown is marked.
struct SubjectBand: View {
    enum Selection: Equatable { case none, everything, subject(LearnSubject) }

    /// How many subjects All shows until the rest are asked for.
    private static let few = 5

    var hasHeadline = false
    var showsAll: Binding<Bool> = .constant(true)
    let selection: Selection
    let choose: (LearnSubject?) -> Void
    @Environment(LearnStore.self) private var store
    @Environment(\.pageWidth) private var width

    private var headline: String {
        switch store.content.progress(store.reading).journey {
        case .new: L("learn_band_title")
        case .started: L("learn_band_started")
        case .quarter: L("learn_band_quarter")
        case .half: L("learn_band_half")
        case .most: L("learn_band_most")
        case .all: L("learn_band_all")
        }
    }

    /// Of the tiles, the first of which takes two: five fill six columns, and all of them eight cells.
    private var columns: Int {
        if showsAll.wrappedValue { return width.columns > 1 ? 4 : 2 }
        return width.hasSide ? 6 : width.columns > 1 ? 3 : 2
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if hasHeadline { Text(headline).font(.title2.bold()).fixedSize(horizontal: false, vertical: true) }
            WideFirstGrid(columns: columns, spacing: 10) {
                if hasHeadline {
                    let current = store.content.currentSubject(store.reading)
                    ForEach(store.content.bandOrder(from: current).prefix(showsAll.wrappedValue ? .max : Self.few)) { subject in
                        tile(subject, label: subject == current ? label(of: subject) : nil)
                    }
                    if showsAll.wrappedValue { everything }
                } else {
                    everything
                    ForEach(LearnSubject.allCases) { tile($0) }
                }
            }
            if hasHeadline {
                Button { showsAll.wrappedValue.toggle() } label: {
                    Text(L(showsAll.wrappedValue ? "learn_show_fewer_subjects" : "learn_show_all_subjects"))
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .padding(.vertical, -10)
            }
        }
        .learnCard(LearnTint.mint.colour)
    }

    /// Over the subject to go on with: whether any of its guides has been opened.
    private func label(of subject: LearnSubject) -> String {
        let isStarted = store.content.guides(of: subject).contains { store.reading.states[$0.id] != nil }
        return L(isStarted ? "continue_learning" : "learn_band_next")
    }

    private var everything: some View {
        tile(L("learn_everything"), store.content.progress(store.reading), selection == .everything) { choose(nil) }
    }

    private func tile(_ subject: LearnSubject, label: String? = nil) -> some View {
        tile(
            subject.title, label: label, store.content.progress(of: subject, store.reading), selection == .subject(subject)
        ) { choose(subject) }
    }

    private func tile(
        _ title: String, label: String? = nil, _ part: GuideProgress, _ isSelected: Bool, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 4) {
                if let label { Text(label).font(.caption.weight(.semibold)).opacity(0.75) }
                Text(title).font(label == nil ? .headline : .title2.bold()).lineLimit(1).minimumScaleFactor(0.8)
                Text(plural("learn_guide_count", part.total)).font(.caption).opacity(0.75)
                ProgressLine(share: Double(part.percent) / 100).opacity(part.percent > 0 ? 1 : 0)
            }
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .foregroundStyle(isSelected ? Color(platform: .systemBackground) : .primary)
            .background(
                isSelected ? Color.primary : Color(platform: .secondarySystemGroupedBackground), in: .rect(cornerRadius: 14)
            )
        }
        .buttonStyle(.plain)
        .disabled(part.total == 0)
        .opacity(part.total == 0 ? 0.45 : 1)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Children in equal columns, the first of them two wide, and each row as high as its highest child.
private struct WideFirstGrid: Layout {
    let columns: Int
    let spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.replacingUnspecifiedDimensions().width
        return CGSize(width: width, height: place(subviews, in: width).map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view, frame) in zip(subviews, place(subviews, in: bounds.width)) {
            view.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: ProposedViewSize(frame.size))
        }
    }

    private func place(_ subviews: Subviews, in width: CGFloat) -> [CGRect] {
        let cell = max((width - CGFloat(columns - 1) * spacing) / CGFloat(columns), 0)
        var frames: [CGRect] = []
        var row = 0
        var column = 0
        var top: CGFloat = 0
        for (index, view) in subviews.enumerated() {
            let span = index == 0 ? min(2, columns) : 1
            if column + span > columns {
                top = (frames.map(\.maxY).max() ?? 0) + spacing
                row = index
                column = 0
            }
            let width = CGFloat(span) * cell + CGFloat(span - 1) * spacing
            let height = view.sizeThatFits(ProposedViewSize(width: width, height: nil)).height
            let highest = max(height, frames[row...].map(\.height).max() ?? 0)
            frames.append(CGRect(x: CGFloat(column) * (cell + spacing), y: top, width: width, height: highest))
            for i in row..<frames.count { frames[i].size.height = highest }
            column += span
        }
        return frames
    }
}
