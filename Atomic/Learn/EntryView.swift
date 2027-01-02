import AtomicCore
import SwiftUI

/// Where the reader is on the page. Apart from the page, so that scrolling redraws only what shows it.
@MainActor @Observable
private final class ReadingPlace {
    /// 0 at the top, 1 at the end.
    var progress = 0.0
    var section = 0
    /// Every section's start, from the top of the page.
    @ObservationIgnored var starts: [Int: CGFloat] = [:]
    @ObservationIgnored var visible = CGRect.zero
    @ObservationIgnored var isLongerThanScreen = false
    /// The section to open at, until the page has settled there.
    @ObservationIgnored var resuming: Int?
    /// Whether the reader has scrolled since the page settled.
    private(set) var hasMoved = false
    /// Whether the place is the reader's own by now, and written down. Opening the page does not make it so: an old
    /// place on this device would count as the latest and win over a newer one that the sync has not brought yet.
    @ObservationIgnored var isOwn = false
    @ObservationIgnored private var scrolled: CGFloat = 0
    @ObservationIgnored private var settledAt: CGFloat?

    /// How far below the top of the screen a section's start counts as being read.
    private static let readingLine: CGFloat = 96
    /// How far the page has to go for it to be the reader who moved it.
    private static let ownMove: CGFloat = 24

    /// The page stands where it was opened. What moves it from here is the reader.
    func settle() { settledAt = scrolled }

    func pageMoved(to page: CGRect) {
        let range = page.height - visible.height
        isLongerThanScreen = visible.height > 0 && range > 1
        scrolled = visible.minY - page.minY
        if !hasMoved, resuming == nil, let settledAt, abs(scrolled - settledAt) > Self.ownMove { hasMoved = true }
        let share = isLongerThanScreen ? min(max(scrolled / range, 0), 1) : 0
        if share != progress { progress = share }
        let read = resuming ?? starts.filter { $0.value <= scrolled + Self.readingLine }.keys.max() ?? 0
        if read != section { section = read }
    }
}

/// A guide or an article as one page to scroll, as on the website.
struct EntryView: View {
    let id: String
    @Environment(LearnStore.self) private var store

    var body: some View {
        if let entry = store.content.entry(id) {
            EntryPage(entry: entry)
        } else {
            ContentStatus(isEmpty: true).task { await store.load() }
        }
    }
}

private struct EntryPage: View {
    let entry: LearnEntry
    @Environment(LearnStore.self) private var store
    @Environment(AccountStore.self) private var account
    @Environment(\.dismiss) private var dismiss
    @State private var place = ReadingPlace()
    @State private var isShowingContents = false
    @Environment(\.pageWidth) private var width

    private static let page = "page"

    private var hasContents: Bool { entry.isGuide && entry.sections.count > 1 }

    private var hasContentsBeside: Bool { hasContents && width.hasSide }

    /// Where the reader left off, here or on another device. What is finished, and an article, open at the top.
    private var start: Int {
        guard entry.isGuide, !store.reading.isFinished(entry.id) else { return 0 }
        return max(0, min(store.reading.section(entry.id), entry.sections.count - 1))
    }

    var body: some View {
        ScrollViewReader { scroll in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    EntryHeader(entry: entry)
                    ForEach(entry.sections.indices, id: \.self) { index in
                        section(index)
                            .id(index)
                            .onGeometryChange(for: CGFloat.self) {
                                $0.frame(in: .named(Self.page)).minY
                            } action: {
                                place.starts[index] = $0
                            }
                    }
                    Button {
                        finish()
                        dismiss()
                    } label: {
                        Text(L("learn_finish")).font(.headline).frame(maxWidth: .infinity)
                    }
                    .glassButton(isProminent: true)
                    .buttonBorderShape(.capsule)
                    .controlSize(.large)
                    .padding(.vertical, 28)
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                // Lines stay readable on a wide screen.
                .frame(maxWidth: 760)
                .frame(maxWidth: .infinity)
                .coordinateSpace(.named(Self.page))
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { place.pageMoved(to: $0) }
            }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { place.visible = $0 }
            .topBar { ReadingBar(place: place) }
            .safeAreaInset(edge: .leading, spacing: 0) {
                if hasContentsBeside {
                    ContentsColumn(entry: entry, place: place) { index in
                        withAnimation { scroll.scrollTo(index, anchor: .top) }
                    }
                }
            }
            .background(Color(platform: .systemBackground))
            // Again when a sync brings another place, unless the reader has begun to read here.
            .task(id: start) {
                if !place.isOwn { await open(at: start, scroll) }
            }
            // For a place further on, on another device. Does nothing when a sync just ran.
            .onAppear { Task { await account.sync() } }
            .sheet(isPresented: $isShowingContents) {
                ContentsPanel(entry: entry, current: place.section) { index in
                    withAnimation { scroll.scrollTo(index, anchor: .top) }
                }
            }
        }
        .onChange(of: place.section) {
            if place.resuming == nil, !store.reading.isFinished(entry.id) { keepPlace() }
        }
        .onChange(of: place.hasMoved) {
            if !place.isOwn { keepPlace() }
        }
        .onChange(of: place.progress) { _, progress in
            if progress >= 0.999, place.resuming == nil, place.isLongerThanScreen, !store.reading.isFinished(entry.id) {
                finish()
            }
        }
        .navigationTitle(entry.topic.map { L("learn_reader_title", $0, entry.kindTitle) } ?? entry.kindTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if hasContents && !hasContentsBeside {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { isShowingContents = true } label: { Label(L("learn_contents"), image: "ic_toc") }
                }
            }
        }
    }

    /// Writes down where the reader is, here and soon on their other devices.
    private func keepPlace() {
        place.isOwn = true
        store.open(entry, section: store.reading.isFinished(entry.id) ? 0 : place.section)
        account.changed()
    }

    private func finish() {
        place.isOwn = true
        store.finish(entry)
        account.changed()
    }

    private func open(at start: Int, _ scroll: ScrollViewProxy) async {
        if start > 0 {
            place.resuming = start
            place.section = start
        } else {
            place.resuming = nil
            // Finished on another device just now.
            if place.section > 0 { scroll.scrollTo(0, anchor: .top) }
        }
        // Pictures arrive late and move what is under them, so the place is taken again until they have.
        for _ in 0..<4 {
            if start > 0 { scroll.scrollTo(start, anchor: .top) }
            try? await Task.sleep(for: .milliseconds(200))
            // Another place has come in, which is opened instead.
            if Task.isCancelled { return }
        }
        place.resuming = nil
        place.settle()
    }

    private func section(_ index: Int) -> some View {
        let section = entry.sections[index]
        return VStack(alignment: .leading, spacing: 16) {
            if hasContents {
                VStack(alignment: .leading, spacing: 4) {
                    if index > 0 { Divider().padding(.bottom, 12) }
                    Text(L("learn_section_of", index + 1, entry.sections.count))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.accentColor)
                    // The first section's title is the entry's own, which the header has.
                    if index > 0 || section.title != entry.title {
                        Text(section.title).font(.title2.bold()).accessibilityAddTraits(.isHeader)
                    }
                }
            }
            EntryBlocks(blocks: section.blocks)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 24)
    }
}

/// How far down the page the reader is.
private struct ReadingBar: View {
    let place: ReadingPlace

    var body: some View {
        Color.clear.frame(height: 3).overlay(alignment: .leading) {
            GeometryReader { space in
                Rectangle().fill(Color.accentColor).frame(width: space.size.width * place.progress)
            }
        }
        .accessibilityHidden(true)
    }
}

/// The sections, numbered, the one being read marked.
private struct ContentsPanel: View {
    let entry: LearnEntry
    let current: Int
    let choose: (Int) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List(entry.sections.indices, id: \.self) { index in
            let isCurrent = index == current
            Button {
                dismiss()
                choose(index)
            } label: {
                ContentsRow(number: index + 1, title: entry.sections[index].title, isCurrent: isCurrent)
            }
            .accessibilityAddTraits(isCurrent ? .isSelected : [])
            .cardRows()
        }
        .pageSurface()
        .panel(title: L("learn_contents"))
    }
}

/// The same beside the page, where there is room for it.
private struct ContentsColumn: View {
    let entry: LearnEntry
    let place: ReadingPlace
    let choose: (Int) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 4) {
                Text(L("learn_contents")).font(.headline).padding(.bottom, 6).accessibilityAddTraits(.isHeader)
                ForEach(entry.sections.indices, id: \.self) { index in
                    let isCurrent = index == place.section
                    Button { choose(index) } label: {
                        ContentsRow(number: index + 1, title: entry.sections[index].title, isCurrent: isCurrent)
                            .font(.subheadline)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(8)
                            .background(isCurrent ? Color.accentColor.opacity(0.12) : .clear, in: .rect(cornerRadius: 12))
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isCurrent ? .isSelected : [])
                }
            }
            .padding(16)
        }
        .frame(width: 280)
        .background(Color(platform: .sideBackground).ignoresSafeArea())
    }
}

private struct ContentsRow: View {
    let number: Int
    let title: String
    let isCurrent: Bool

    var body: some View {
        HStack(spacing: 12) {
            Text(number, format: .number)
                .font(.subheadline.bold())
                .frame(width: 30, height: 30)
                .foregroundStyle(isCurrent ? Color.onAccent : .primary)
                .background(isCurrent ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.quaternary), in: .circle)
            Text(title)
                .fontWeight(isCurrent ? .bold : .regular)
                .foregroundStyle(isCurrent ? Color.accentColor : .primary)
                .multilineTextAlignment(.leading)
        }
    }
}

/// The title with what the entry is, its reading time and its picture, in the subject's colour.
private struct EntryHeader: View {
    let entry: LearnEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text([entry.kindTitle, entry.subject?.title, entry.level?.title].compactMap { $0 }.joined(separator: " · "))
                .font(.subheadline.weight(.semibold))
            Text(entry.title).font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
            Text(entry.isGuide ? L("learn_min_read", entry.minutes) : L("learn_entry_meta", entry.day, entry.minutes))
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if let url = entry.imageURL { EntryHero(url: url, isCover: entry.isGuide).padding(.top, 6) }
        }
        .fixedSize(horizontal: false, vertical: true)
        .learnCard(entry.tint.colour, padding: 20)
    }
}

/// An article's picture whole, or only the illustration on a guide's cover, whose title the header has as text.
private struct EntryHero: View {
    let url: URL
    let isCover: Bool
    @State private var picture: CGImage?
    @State private var hasFailed = false

    var body: some View {
        if !hasFailed {
            Color.clear
                .aspectRatio(picture.map { CGFloat($0.width) / CGFloat($0.height) } ?? 16 / 9, contentMode: .fit)
                .overlay {
                    if let picture { Image(decorative: picture, scale: 1).resizable().transition(.opacity) } else { ProgressView() }
                }
                .clipShape(.rect(cornerRadius: 14))
                .accessibilityHidden(true)
                .task {
                    guard picture == nil else { return }
                    let loaded = await Self.load(WordPressPosts.thumbnail(url, width: 1200), isCover: isCover)
                    guard !Task.isCancelled else { return }
                    withAnimation { picture = loaded }
                    hasFailed = loaded == nil
                }
        }
    }

    private nonisolated static func load(_ url: URL, isCover: Bool) async -> CGImage? {
        guard let image = await OfflineMode.picture(at: url, largest: 1600) else { return nil }
        return isCover ? panel(of: image) ?? image : image
    }

    /// The illustration on a cover. Finding it takes the picture's pixels.
    private nonisolated static func panel(of cover: CGImage) -> CGImage? {
        let (width, height) = (cover.width, cover.height)
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let isDrawn = pixels.withUnsafeMutableBytes { bytes -> Bool in
            guard let context = CGContext(
                data: bytes.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.draw(cover, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard isDrawn else { return nil }
        let box = CoverPanel.find(pixels: pixels, width: width, height: height)
        return cover.cropping(to: CGRect(x: box.x, y: box.y, width: box.width, height: box.height))
    }
}
