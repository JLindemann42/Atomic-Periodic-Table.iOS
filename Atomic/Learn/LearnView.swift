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
    @State private var tab = LearnSectionTab.all
    @State private var shelf: LearnShelf?
    @State private var query = ""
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
                    case .all: AllSection(show: show)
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
        .environment(games)
        .playing(games)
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

    var body: some View {
        if isEmpty {
            Group {
                if store.isLoading {
                    HStack(spacing: 10) {
                        ProgressView()
                        Text(L("learn_content_loading"))
                    }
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

/// Every subject with its guides, on the website's mint band. The one that is shown is marked.
struct SubjectBand: View {
    enum Selection: Equatable { case none, everything, subject(LearnSubject) }

    var hasHeadline = false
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

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if hasHeadline { Text(headline).font(.title2.bold()).fixedSize(horizontal: false, vertical: true) }
            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: width.hasSide ? 6 : width.columns > 1 ? 3 : 2),
                spacing: 10
            ) {
                tile(L("learn_everything"), store.content.progress(store.reading), selection == .everything) { choose(nil) }
                ForEach(LearnSubject.allCases) { subject in
                    tile(
                        subject.title, store.content.progress(of: subject, store.reading), selection == .subject(subject)
                    ) { choose(subject) }
                }
            }
        }
        .learnCard(LearnTint.mint.colour)
    }

    private func tile(
        _ title: String, _ part: GuideProgress, _ isSelected: Bool, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline).lineLimit(1).minimumScaleFactor(0.8)
                Text(plural("learn_guide_count", part.total)).font(.caption).opacity(0.75)
                ProgressLine(share: Double(part.percent) / 100).opacity(part.percent > 0 ? 1 : 0)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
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
