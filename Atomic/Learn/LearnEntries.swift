import AtomicCore
import SwiftUI

/// Guides or articles as covers, two beside each other on a phone.
struct CoverGrid: View {
    let entries: [LearnEntry]
    @State private var width: CGFloat = 0

    /// The widths at which there are more columns are the website's.
    private var columns: Int { width >= 1440 ? 5 : width >= 1120 ? 4 : width >= 640 ? 3 : 2 }

    var body: some View {
        LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: 14, alignment: .top), count: columns),
            alignment: .leading, spacing: 18
        ) {
            ForEach(entries) { EntryCover(entry: $0) }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }
}

/// The first row of covers, or the first two rows where a row has two.
struct CoverShelf: View {
    let entries: [LearnEntry]
    @Environment(\.pageWidth) private var width

    var body: some View {
        // As many as `CoverGrid` has in a row, less the page's margins.
        CoverGrid(entries: Array(entries.prefix((672..<1152).contains(width.points) ? 3 : 4)))
    }
}

private struct EntryCover: View {
    let entry: LearnEntry
    @Environment(LearnStore.self) private var store

    var body: some View {
        let percent = store.reading.percent(entry)
        NavigationLink(value: Route.entry(entry.id)) {
            VStack(alignment: .leading, spacing: 6) {
                entry.tint.colour
                    .aspectRatio(4 / 3, contentMode: .fit)
                    .overlay {
                        LearnPicture(url: entry.imageURL, width: 640) {
                            if entry.imageURL == nil {
                                Text(entry.title).font(.headline).multilineTextAlignment(.center).padding(10)
                            }
                        }
                    }
                    .clipShape(.rect(cornerRadius: 16))
                    .overlay(alignment: .topTrailing) {
                        if store.reading.isFinished(entry.id) { DoneMark().padding(8) }
                    }
                Text(entry.title).font(.subheadline.weight(.semibold)).lineLimit(3)
                Text(entry.caption).font(.caption).foregroundStyle(.secondary)
                if (1..<100).contains(percent) { ProgressLine(share: Double(percent) / 100) }
            }
            .multilineTextAlignment(.leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}

/// Says that a guide or an article has been read to its end.
struct DoneMark: View {
    var body: some View {
        Icon("ic_check", size: 16, relativeTo: .caption)
            .foregroundStyle(Color.onAccent)
            .padding(4)
            .background(Color.accentColor, in: .circle)
            .accessibilityHidden(false)
            .accessibilityLabel(L("learn_read"))
    }
}

/// The small picture at the start of a row, or the title's first letters.
struct EntryTile: View {
    let entry: LearnEntry

    var body: some View {
        if let url = entry.imageURL {
            entry.tint.colour
                .frame(width: 80, height: 60)
                .overlay { LearnPicture(url: url, width: 320) { EmptyView() } }
                .clipShape(.rect(cornerRadius: 12))
        } else {
            LetterTile(text: entry.tile, tint: entry.tint, size: 56)
        }
    }
}

struct LetterTile: View {
    let text: String
    let tint: LearnTint
    let size: CGFloat

    var body: some View {
        Text(text)
            .font(.system(size: size * 0.4, weight: .semibold, design: .rounded))
            .frame(width: size, height: size)
            .background(tint.colour, in: .rect(cornerRadius: size / 4))
            .accessibilityHidden(true)
    }
}

/// A guide or an article in a list of results.
struct EntryRow: View {
    let entry: LearnEntry
    @Environment(LearnStore.self) private var store

    var body: some View {
        NavigationLink(value: Route.entry(entry.id)) {
            HStack(spacing: 12) {
                EntryTile(entry: entry)
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.title).font(.headline).lineLimit(2)
                    Text(entry.caption).font(.caption).foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                if store.reading.isFinished(entry.id) { DoneMark() }
            }
            .learnCard(padding: 12)
        }
        .buttonStyle(.plain)
    }
}
