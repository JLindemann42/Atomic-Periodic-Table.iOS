import SwiftUI

/// How a table or a tool is presented in its tab's list.
struct DirectoryEntry {
    let titleKey: String
    let textKey: String
    /// The short name on its chip.
    let chipKey: String
    let icon: String

    init(_ titleKey: String, _ textKey: String, _ chipKey: String, _ icon: String) {
        self.titleKey = titleKey
        self.textKey = textKey
        self.chipKey = chipKey
        self.icon = icon
    }
}

protocol DirectoryItem: CaseIterable, Identifiable, Hashable, RawRepresentable<String> {
    /// Names its order and its use in the settings.
    static var directory: String { get }
    var entry: DirectoryEntry { get }
    var isPro: Bool { get }
    var route: Route { get }
    /// What opening it counts as in the statistics.
    var usage: Usage? { get }
}

/// The user's order and how often each item has been opened, kept as text: "alloys,isotopes" and "isotopes=3,alloys=1".
enum DirectoryStore {
    static func orderKey<Item: DirectoryItem>(_: Item.Type) -> String { "\(Item.directory).order" }
    static func usesKey<Item: DirectoryItem>(_: Item.Type) -> String { "\(Item.directory).uses" }

    /// All the items: one that is newer than the saved order comes last.
    static func ordered<Item: DirectoryItem>(_ saved: String) -> [Item] {
        let known = saved.split(separator: ",").compactMap { Item(rawValue: String($0)) }
        return known + Item.allCases.filter { !known.contains($0) }
    }

    static func moved<Item: DirectoryItem>(_ items: [Item], _ from: IndexSet, _ to: Int) -> String {
        var moved = items
        moved.move(fromOffsets: from, toOffset: to)
        return moved.map(\.rawValue).joined(separator: ",")
    }

    static func uses(_ saved: String) -> [String: Int] {
        var uses: [String: Int] = [:]
        for pair in saved.split(separator: ",") {
            let parts = pair.split(separator: "=")
            if parts.count == 2 { uses[String(parts[0])] = Int(parts[1]) }
        }
        return uses
    }

    static func text(_ uses: [String: Int]) -> String {
        uses.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: ",")
    }
}

#if os(iOS)
/// A tab's list, as Android has it: chips for the most used, a button to change the order, and the items.
struct DirectoryList<Item: DirectoryItem>: View {
    @Environment(Entitlements.self) private var entitlements
    @AppStorage private var order: String
    @AppStorage private var uses: String
    @State private var editMode = EditMode.inactive
    @Environment(\.pageWidth) private var width

    init() {
        _order = AppStorage(wrappedValue: "", DirectoryStore.orderKey(Item.self))
        _uses = AppStorage(wrappedValue: "", DirectoryStore.usesKey(Item.self))
    }

    private var items: [Item] { DirectoryStore.ordered(order) }

    private var mostUsed: [Item] {
        let uses = DirectoryStore.uses(self.uses)
        // Sorting keeps no promise about ties, so the place in the list settles them.
        return Array(Item.allCases).enumerated()
            .sorted { a, b in
                let (x, y) = (uses[a.element.rawValue] ?? 0, uses[b.element.rawValue] ?? 0)
                return x == y ? a.offset < b.offset : x > y
            }
            .map(\.element)
    }

    var body: some View {
        Group {
            // Only a list can be put in another order.
            if width.columns > 1, editMode != .active {
                RowList(items, id: \.self) { .route($0.route) } row: { item in
                    described(item).accessibilityIdentifier(item.entry.titleKey)
                }
            } else {
                list
            }
        }
        // The chips are close above the list, which needs no more room there.
        .contentMargins(.top, 8, for: .scrollContent)
        // Before the bar, whose own scroll view would get the clearance too.
        .floatingButtons { AskAtomicButton() }
        .topBar {
            ChipBar {
                ForEach(mostUsed) { item in
                    NavigationLink(value: item.route) { Text(L(item.entry.chipKey)) }.buttonStyle(ChipStyle())
                }
            } accessory: {
                Divider().frame(height: 24).padding(.trailing, 6)
                editButton
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
        }
    }

    private var list: some View {
        List {
            ForEach(items) { item in
                NavigationLink(value: item.route) { described(item) }.accessibilityIdentifier(item.entry.titleKey)
            }
            .onMove { from, to in order = DirectoryStore.moved(items, from, to) }
            .cardRows()
        }
        .pageSurface()
        .environment(\.editMode, $editMode)
    }

    private var editButton: some View {
        let isEditing = editMode == .active
        return Button {
            withAnimation { editMode = isEditing ? .inactive : .active }
        } label: {
            Icon(isEditing ? "ic_check_2" : "ic_edit", size: 20)
                .foregroundStyle(isEditing ? Color.onAccent : Color.accentColor)
                .frame(width: 36, height: 36)
                .background(isEditing ? Color.accentColor : Color.accentColor.opacity(0.15), in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L("ios_reorder"))
        .padding(.trailing, 6)
    }

    private func described(_ item: Item) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(label(item.entry.titleKey)).font(.headline)
                    if item.isPro && !entitlements.hasPro {
                        Label { Text(L("get_pro_short")) } icon: { Icon("ic_lock", size: 14, relativeTo: .caption) }
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Text(L(item.entry.textKey)).font(.subheadline).foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.leading)
        } icon: {
            Icon(item.entry.icon).foregroundStyle(Color.accentColor)
        }
    }
}
#endif

/// Counts one use each time its item is opened, but not when somebody comes back to it from a screen above.
private struct UseCounter<Item: DirectoryItem>: ViewModifier {
    let item: Item
    @AppStorage private var uses: String
    @State private var isCounted = false

    init(item: Item) {
        self.item = item
        _uses = AppStorage(wrappedValue: "", DirectoryStore.usesKey(Item.self))
    }

    func body(content: Content) -> some View {
        content.onAppear {
            guard !isCounted else { return }
            isCounted = true
            var counts = DirectoryStore.uses(uses)
            counts[item.rawValue, default: 0] += 1
            uses = DirectoryStore.text(counts)
            if let usage = item.usage { Usage.count(usage) }
        }
    }
}

extension View {
    func countingUse<Item: DirectoryItem>(of item: Item) -> some View { modifier(UseCounter(item: item)) }
}

/// Its content, or the PRO page for somebody who has not bought what it needs.
struct ProGate<Content: View>: View {
    @Environment(Entitlements.self) private var entitlements
    let isPro: Bool
    @ViewBuilder let content: () -> Content

    var body: some View {
        if isPro && !entitlements.hasPro { ProView() } else { content() }
    }
}
