import SwiftUI

/// How a table or a tool is presented in its tab's list.
struct DirectoryEntry {
    let titleKey: String
    let textKey: String
    let icon: String

    init(_ titleKey: String, _ textKey: String, _ icon: String) {
        self.titleKey = titleKey
        self.textKey = textKey
        self.icon = icon
    }
}

struct DirectoryRow: View {
    @Environment(Entitlements.self) private var entitlements
    let entry: DirectoryEntry
    let isPro: Bool
    let route: Route

    var body: some View {
        NavigationLink(value: route) {
            Label {
                VStack(alignment: .leading) {
                    HStack {
                        Text(label(entry.titleKey))
                        if isPro && !entitlements.hasPro {
                            Label(L("get_pro_short"), systemImage: "lock.fill").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Text(L(entry.textKey)).font(.caption).foregroundStyle(.secondary)
                }
            } icon: {
                Image(systemName: entry.icon)
            }
        }
        .accessibilityIdentifier(entry.titleKey)
    }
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
