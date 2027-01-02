import SwiftUI

/// What a page has more of on an iPad, a Mac or a phone on its side, from its width. The limits are Android's, from
/// `WideScreen.kt`.
struct PageWidth: Equatable {
    var points: CGFloat = 0

    /// Text and settings are hard to follow across a wide page, so they stop here and are centred.
    static let text: CGFloat = 840

    /// How many columns a list has room for. Each is about as wide as a phone.
    var columns: Int { min(max(Int(points / 400), 1), 3) }

    /// Room for two parts of a page beside each other.
    var hasTwoParts: Bool { points >= 760 }

    /// Room for something beside a page of text.
    var hasSide: Bool { points >= 1000 }

    /// What is left on each side of a page of text, or nil for the system's own margins.
    var margin: CGFloat? {
        let side = (points - Self.text) / 2
        return side > 20 ? side : nil
    }
}

private struct PageWidthKey: EnvironmentKey {
    static let defaultValue = PageWidth()
}

extension EnvironmentValues {
    var pageWidth: PageWidth {
        get { self[PageWidthKey.self] }
        set { self[PageWidthKey.self] = newValue }
    }
}

private struct PageWidthReader: ViewModifier {
    @State private var width = PageWidth()

    func body(content: Content) -> some View {
        content
            .environment(\.pageWidth, width)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = PageWidth(points: $0) }
    }
}

private struct TextPage: ViewModifier {
    @Environment(\.pageWidth) private var width

    func body(content: Content) -> some View {
        content
            .contentMargins(.horizontal, width.margin, for: .scrollContent)
            #if os(macOS)
            .scrollContentBackground(.hidden)
            .background(Color(platform: .systemGroupedBackground))
            #endif
    }
}

extension View {
    /// Tells the screens inside how wide this one is.
    func readingPageWidth() -> some View { modifier(PageWidthReader()) }

    /// Keeps a list or a form to the width of a page of text.
    func textPage() -> some View { modifier(TextPage()) }
}

/// What a row does when it is pressed.
enum RowTarget {
    case none
    case route(Route)
    case action(() -> Void)
}

/// Rows in one list on a phone, and as cards in columns where there is room.
struct RowList<Item, ID: Hashable, Row: View>: View {
    let items: [Item]
    let id: KeyPath<Item, ID>
    /// On a phone, rows straight on the page and not on a card.
    let isPlain: Bool
    let target: (Item) -> RowTarget
    @ViewBuilder let row: (Item) -> Row
    @Environment(\.pageWidth) private var width

    init(
        _ items: [Item], id: KeyPath<Item, ID>, isPlain: Bool = false, target: @escaping (Item) -> RowTarget = { _ in .none },
        @ViewBuilder row: @escaping (Item) -> Row
    ) {
        self.items = items
        self.id = id
        self.isPlain = isPlain
        self.target = target
        self.row = row
    }

    private var isGrid: Bool {
        #if os(macOS)
        true
        #else
        width.columns > 1
        #endif
    }

    var body: some View {
        if isGrid {
            ScrollView {
                LazyVGrid(
                    columns: Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .top), count: width.columns),
                    spacing: 12
                ) {
                    ForEach(items, id: id) { item in
                        switch target(item) {
                        case .none: card(item)
                        case .route(let route): NavigationLink(value: route) { card(item) }.buttonStyle(.plain)
                        case .action(let action): Button(action: action) { card(item) }.buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            }
            .background(Color(platform: .pageBackground))
        } else if isPlain {
            List(items, id: id) { listRow($0) }.listStyle(.plain)
        } else {
            List(items, id: id) { listRow($0).cardRows() }.pageSurface()
        }
    }

    @ViewBuilder private func listRow(_ item: Item) -> some View {
        switch target(item) {
        case .none: row(item)
        case .route(let route): NavigationLink(value: route) { row(item) }
        case .action(let action):
            Button(action: action) { row(item).contentShape(.rect) }.buttonStyle(.plain)
        }
    }

    private func card(_ item: Item) -> some View {
        row(item)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 60, maxHeight: .infinity, alignment: .leading)
            .pointerCard(cornerRadius: 18)
            .contentShape(.rect)
    }
}

extension View {
    /// A card that answers to a pointer over it.
    func pointerCard(cornerRadius: CGFloat) -> some View { modifier(PointerCard(cornerRadius: cornerRadius)) }
}

private struct PointerCard: ViewModifier {
    let cornerRadius: CGFloat
    @State private var isPointedAt = false

    func body(content: Content) -> some View {
        content
            .background(Color(platform: .cardBackground), in: .rect(cornerRadius: cornerRadius))
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .strokeBorder(isPointedAt ? AnyShapeStyle(Color.accentColor.opacity(0.6)) : AnyShapeStyle(Color.primary.opacity(0.06)))
                    .allowsHitTesting(false)
            }
            .onHover { isPointedAt = $0 }
    }
}

/// A row of a table: a name with what is said about it below, and a value at the end.
struct TableRow: View {
    let title: String
    var subtitle: String?
    var note: String?
    var value: String?

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                Group {
                    if let subtitle { Text(subtitle) }
                    if let note { Text(note) }
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 8)
            if let value { Text(value).foregroundStyle(.secondary).multilineTextAlignment(.trailing) }
        }
        .contentShape(.rect)
    }
}
