import AtomicCore
import SwiftUI

/// Android's bottom bar, in its order.
enum MainTab: Hashable {
    case home, tables, tools, learn, pro
}

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(Entitlements.self) private var entitlements

    var body: some View {
        @Bindable var model = model
        TabView(selection: $model.tab) {
            TabStack { WithElements { PeriodicTableView(table: $0) }.mainScreen(title: L("ios_home")) }
                .tabItem { Label(L("ios_home"), systemImage: "square.grid.3x3.fill") }
                .tag(MainTab.home)
            TabStack { TablesView().mainScreen(title: L("Tables")) }
                .tabItem { Label(L("Tables"), systemImage: "tablecells") }
                .tag(MainTab.tables)
            TabStack { ToolsView().mainScreen(title: L("tools")) }
                .tabItem { Label(L("tools"), systemImage: "wrench.and.screwdriver") }
                .tag(MainTab.tools)
            TabStack {
                NotPortedView(title: L("learn_title"), icon: "graduationcap")
                    .floatingButtons { AskAtomicButton() }
                    .mainScreen(title: L("learn_title"))
            }
                .tabItem { Label(L("learn_title"), systemImage: "graduationcap") }
                .tag(MainTab.learn)
            TabStack { ProView().floatingButtons { AskAtomicButton() }.mainScreen(title: L("pro_title")) }
                .tabItem { Label(entitlements.hasPro ? L("get_pro_short") : L("get_pro"), systemImage: "star") }
                .tag(MainTab.pro)
        }
    }
}

/// Stands where Android has something that this app lacks.
struct NotPortedView: View {
    let title: String
    let icon: String

    var body: some View {
        ContentUnavailableView(title, systemImage: icon, description: Text(L("ios_not_ported")))
    }
}

/// Shows its content once the element data is loaded.
struct WithElements<Content: View>: View {
    @Environment(AppModel.self) private var model
    @ViewBuilder let content: (ElementTable) -> Content

    var body: some View {
        switch model.state {
        case .loading: ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        case .ready(let table): content(table)
        case .failed(let message): ContentUnavailableView(message, systemImage: "exclamationmark.triangle")
        }
    }
}
