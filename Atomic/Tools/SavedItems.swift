import SwiftUI

/// Something the user keeps in a tool: what to call it, and what to put back into the tool's fields.
struct SavedItem: Codable, Hashable, Identifiable {
    let title: String
    let fields: [String]

    var id: String { title }

    static func key(for tool: Tool) -> String { "saved.\(tool.rawValue)" }

    static func read(_ data: Data) -> [SavedItem] { (try? JSONDecoder().decode([SavedItem].self, from: data)) ?? [] }

    static func write(_ items: [SavedItem]) -> Data { (try? JSONEncoder().encode(items)) ?? Data() }
}

/// The star that saves what is in the tool, or takes it out again. Only with PRO, as on Android.
struct SaveButton: View {
    /// Nil while there is nothing to save.
    let current: SavedItem?
    @AppStorage private var data: Data
    @Environment(Entitlements.self) private var entitlements

    init(tool: Tool, current: SavedItem?) {
        self.current = current
        _data = AppStorage(wrappedValue: Data(), SavedItem.key(for: tool))
    }

    var body: some View {
        if entitlements.hasPro {
            let items = SavedItem.read(data)
            let isSaved = items.contains { $0.id == current?.id }
            Button {
                guard let current else { return }
                data = SavedItem.write(isSaved ? items.filter { $0.id != current.id } : items + [current])
            } label: {
                Image(systemName: isSaved ? "star.fill" : "star")
            }
            .buttonStyle(.borderless)
            .disabled(current == nil)
            .accessibilityLabel(label("unit_add_favorite"))
            .accessibilityAddTraits(isSaved ? .isSelected : [])
        }
    }
}

struct SavedSection: View {
    let restore: (SavedItem) -> Void
    @AppStorage private var data: Data
    @Environment(Entitlements.self) private var entitlements
    @Environment(\.push) private var push

    init(tool: Tool, restore: @escaping (SavedItem) -> Void) {
        self.restore = restore
        _data = AppStorage(wrappedValue: Data(), SavedItem.key(for: tool))
    }

    var body: some View {
        let items = SavedItem.read(data)
        Section(label("calc_favorites")) {
            if !entitlements.hasPro {
                Text(L("calc_no_pro_text")).foregroundStyle(.secondary)
                Button(L("get_pro_title")) { push(.pro) }.frame(maxWidth: .infinity)
            } else if items.isEmpty {
                Text(L("calc_no_favorites")).foregroundStyle(.secondary)
            } else {
                ForEach(items) { item in
                    Button(item.title) { restore(item) }
                }
                .onDelete { places in
                    var left = items
                    left.remove(atOffsets: places)
                    data = SavedItem.write(left)
                }
            }
        }
    }
}
