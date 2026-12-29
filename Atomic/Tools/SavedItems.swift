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
            .buttonStyle(.borderless)
            .disabled(current == nil)
            .accessibilityLabel(label("unit_add_favorite"))
            .accessibilityAddTraits(isSaved ? .isSelected : [])
        }
    }
}

struct SavedSection: View {
    let title: (SavedResult) -> String
    let restore: (SavedResult) -> Void
    @AppStorage private var data: Data
    @Environment(Entitlements.self) private var entitlements
    @Environment(AccountStore.self) private var account
    @Environment(\.push) private var push

    init(tool: Tool, title: @escaping (SavedResult) -> String, restore: @escaping (SavedResult) -> Void) {
        self.title = title
        self.restore = restore
        _data = AppStorage(wrappedValue: Data(), SavedResults.key(for: tool))
    }

    var body: some View {
        let results = SavedResult.shown(SavedResults.decode(data))
        Section(label("calc_favorites")) {
            if !entitlements.hasPro {
                Text(L("calc_no_pro_text")).foregroundStyle(.secondary)
                Button(L("get_pro_title")) { push(.pro) }.frame(maxWidth: .infinity)
            } else if results.isEmpty {
                Text(L("calc_no_favorites")).foregroundStyle(.secondary)
            } else {
                ForEach(results) { result in
                    Button(title(result)) { restore(result) }
                }
                .onDelete { places in
                    data = SavedResults.encode(places.reduce(SavedResults.decode(data)) {
                        SavedResult.removing(results[$1].key, from: $0)
                    })
                    account.changed()
                }
            }
        }
    }
}
