import AtomicCore
import SwiftUI

/// Android's bottom bar, in its order.
enum MainTab: Hashable {
    case home, tables, tools, learn, pro
}

#if os(iOS)
struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(Entitlements.self) private var entitlements
    @AppStorage(SettingsKey.introductionShown) private var isIntroduced = false

    var body: some View {
        @Bindable var model = model
        TabView(selection: $model.tab) {
            TabStack { WithElements { PeriodicTableView(table: $0) }.mainScreen(title: L("ios_home")) }
                .tabItem { Label(L("ios_home"), image: "ic_grid") }
                .tag(MainTab.home)
            TabStack { TablesView().mainScreen(title: L("Tables")) }
                .tabItem { Label(L("Tables"), image: "ic_menu") }
                .tag(MainTab.tables)
            TabStack { ToolsView().mainScreen(title: L("tools")) }
                .tabItem { Label(L("tools"), image: "ic_tools") }
                .tag(MainTab.tools)
            TabStack {
                LearnView().mainScreen(title: L("learn_title"))
            }
                .tabItem { Label(L("learn_title"), image: "ic_learn") }
                .tag(MainTab.learn)
            TabStack { ProView().textPage().floatingButtons { AskAtomicButton() }.mainScreen(title: L("pro_title")) }
                .tabItem { Label(entitlements.hasPro ? L("get_pro_short") : L("get_pro"), image: "ic_star") }
                .tag(MainTab.pro)
        }
        .fullScreenCover(isPresented: Binding { !isIntroduced } set: { isIntroduced = !$0 }) {
            IntroductionView { isIntroduced = true }
        }
    }
}

#endif

/// Stands where Android has something that this app lacks.
struct NotPortedView: View {
    let title: String
    let icon: String

    var body: some View {
        ContentUnavailableView(title, image: icon, description: Text(L("ios_not_ported")))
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
