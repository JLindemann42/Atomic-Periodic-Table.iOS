import SwiftUI

/// Every screen that is pushed, so that any tab can open any of them.
enum Route: Hashable {
    /// By the element's key.
    case element(String)
    case table(ReferenceTable)
    case tool(Tool)
    /// A guide or an article, by its id.
    case entry(String)
    case search, account, settings, pro
    case favouriteBar, cardOrder, units, report, licences, credits, about
}

/// A tab's navigation stack.
struct TabStack<Content: View>: View {
    /// True for the stack in the Mac's window, which opens what the menus ask for.
    var answersMenu = false
    @State private var path: [Route] = []
    @Environment(AppModel.self) private var model
    @ViewBuilder let content: () -> Content

    var body: some View {
        NavigationStack(path: $path) {
            content().navigationDestination(for: Route.self) { route in
                #if os(macOS)
                screen(route)
                #else
                // Android's bottom bar belongs to the main screens only.
                screen(route).toolbar(.hidden, for: .tabBar)
                #endif
            }
        }
        .environment(\.push) { path.append($0) }
        .readingPageWidth()
        .formStyle(.grouped)
        #if os(macOS)
        .onChange(of: model.request) { _, route in
            guard answersMenu, let route else { return }
            model.request = nil
            if path.last != route { path.append(route) }
        }
        #endif
    }

    @ViewBuilder private func screen(_ route: Route) -> some View {
        switch route {
        case .element(let key): ElementDetailView(key: key)
        case .table(let table): table.screen
        case .tool(let tool): tool.screen
        case .search: WithElements { ElementSearchView(table: $0) }
        case .account: AccountView().textPage()
        case .entry(let id): EntryView(id: id)
        case .settings: SettingsView().textPage()
        case .pro: ProView().textPage().navigationTitle(L("pro_title")).navigationBarTitleDisplayMode(.inline)
        case .favouriteBar: FavouriteBarSettingsView().textPage()
        case .cardOrder: CardOrderView().textPage()
        case .units: UnitSettingsView().textPage()
        case .report: ReportView().textPage()
        case .licences: LicencesView().textPage()
        case .credits: CreditsView().textPage()
        case .about: AboutView().textPage()
        }
    }
}

private struct PushKey: EnvironmentKey {
    static let defaultValue: (Route) -> Void = { _ in }
}

extension EnvironmentValues {
    /// Opens a screen from where a `NavigationLink` cannot: a menu, or a panel over the stack.
    var push: (Route) -> Void {
        get { self[PushKey.self] }
        set { self[PushKey.self] = newValue }
    }
}
