import AtomicCore
import SwiftUI

extension Tool {
    /// Where an account keeps what is saved in this tool.
    var savedKind: SavedResult.Kind? {
        switch self {
        case .calculator: .compounds
        case .units: .unitConversions
        case .balancer: .equations
        case .idealGas: .idealGas
        case .dictionary: nil
        }
    }
}

/// The results that are kept in a tool, in the settings.
enum SavedResults {
    static func key(for tool: Tool) -> String { "saved.\(tool.rawValue)" }

    static func decode(_ data: Data) -> [SavedResult] { (try? JSONDecoder().decode([SavedResult].self, from: data)) ?? [] }

    static func encode(_ results: [SavedResult]) -> Data { (try? JSONEncoder().encode(results)) ?? Data() }

    static func read(_ tool: Tool) -> [SavedResult] { UserDefaults.standard.data(forKey: key(for: tool)).map(decode) ?? [] }

    static func write(_ results: [SavedResult], _ tool: Tool) { UserDefaults.standard.set(encode(results), forKey: key(for: tool)) }
}

/// The star that saves what is in the tool, or takes it out again. Only with PRO, as on Android.
struct SaveButton: View {
    /// Nil while there is nothing to save.
    let current: SavedResult?
    @AppStorage private var data: Data
    @Environment(Entitlements.self) private var entitlements
    @Environment(AccountStore.self) private var account

    init(tool: Tool, current: SavedResult?) {
        self.current = current
        _data = AppStorage(wrappedValue: Data(), SavedResults.key(for: tool))
    }

    var body: some View {
        if entitlements.hasPro {
            let results = SavedResults.decode(data)
            let isSaved = results.contains { $0.key == current?.key && !$0.isDeleted }
            Button {
                guard let current else { return }
                data = SavedResults.encode(
                    isSaved ? SavedResult.removing(current.key, from: results) : SavedResult.adding(current, to: results)
                )
                account.changed()
            } label: {
                Image(systemName: isSaved ? "star.fill" : "star")
            }
            .disabled(current == nil)
            .accessibilityLabel(label("unit_add_favorite"))
            .accessibilityAddTraits(isSaved ? .isSelected : [])
        }
    }
}

/// How a saved result is shown, and what copying it gives.
struct SavedText {
    let title: String
    var detail: String?
    let copy: String
}

/// What is saved in a tool, for the tool to show where it belongs: short ones as `chips` under the result with a `note`
/// at the end of the page when there are none, longer ones as `rows`.
@MainActor struct SavedItems {
    let tool: Tool
    let text: (SavedResult) -> SavedText
    let restore: (SavedResult) -> Void

    var chips: some View { SavedList(look: .chips, items: self) }
    var rows: some View { SavedList(look: .rows, items: self) }
    var note: some View { SavedList(look: .note, items: self) }
}

private struct SavedList: View {
    enum Look { case chips, rows, note }

    let look: Look
    let items: SavedItems
    @AppStorage private var data: Data
    @Environment(Entitlements.self) private var entitlements
    @Environment(AccountStore.self) private var account
    @Environment(\.push) private var push

    init(look: Look, items: SavedItems) {
        self.look = look
        self.items = items
        _data = AppStorage(wrappedValue: Data(), SavedResults.key(for: items.tool))
    }

    var body: some View {
        // The newest first.
        let results: [SavedResult] = entitlements.hasPro ? SavedResult.shown(SavedResults.decode(data)).reversed() : []
        if look == .chips {
            if !results.isEmpty {
                GlassGroup { FlowLayout { ForEach(results, content: chip) } }
            }
        } else if look == .rows || results.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                ToolHeading(label("calc_favorites"))
                VStack(alignment: .leading, spacing: 0) {
                    if !entitlements.hasPro {
                        Text(L("calc_no_pro_text")).foregroundStyle(.secondary).padding(.vertical, 8)
                        Button(L("get_pro_title")) { push(.pro) }.glassButton(isProminent: true).padding(.vertical, 8)
                    } else if results.isEmpty {
                        Text(L("calc_no_favorites")).foregroundStyle(.secondary).padding(.vertical, 8)
                    } else {
                        ForEach(results) { result in
                            if result.id != results.first?.id { Divider() }
                            row(result)
                        }
                    }
                }
                .toolCard()
            }
        }
    }

    private func chip(_ result: SavedResult) -> some View {
        Button { items.restore(result) } label: { Text(items.text(result).title).toolCapsule() }
            .buttonStyle(.plain)
            .contextMenu { actions(result) }
    }

    private func row(_ result: SavedResult) -> some View {
        let text = items.text(result)
        return HStack {
            Button { items.restore(result) } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(text.title)
                    if let detail = text.detail { Text(detail).font(.subheadline).foregroundStyle(.secondary) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .contextMenu { actions(result) }
            Menu { actions(result) } label: {
                Image(systemName: "ellipsis").foregroundStyle(.secondary).frame(width: 44, height: 44).contentShape(.rect)
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .menuIndicator(.hidden)
            .fixedSize()
            .accessibilityLabel("\(L("label_copy")), \(L("label_remove"))")
        }
        .padding(.vertical, 4)
        .frame(minHeight: 52)
    }

    @ViewBuilder private func actions(_ result: SavedResult) -> some View {
        Button { copy(items.text(result).copy) } label: { Label(L("label_copy"), systemImage: "doc.on.doc") }
        Button(role: .destructive) {
            data = SavedResults.encode(SavedResult.removing(result.key, from: SavedResults.decode(data)))
            account.changed()
        } label: { Label(L("label_remove"), systemImage: "trash") }
    }

    private func copy(_ text: String) {
        #if os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        #else
        UIPasteboard.general.string = text
        #endif
    }
}
