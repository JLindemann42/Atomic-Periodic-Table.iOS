import SwiftUI

/// Every screen that is pushed, so that any tab can open any of them.
enum Route: Hashable {
    /// By the element's key.
    case element(String)
    case table(ReferenceTable)
    case tool(Tool)
    case search, account, settings, pro
    case favouriteBar, cardOrder, units, report, licences, credits, about
}

/// A tab's navigation stack.
struct TabStack<Content: View>: View {
    @State private var path: [Route] = []
    @ViewBuilder let content: () -> Content

    var body: some View {
        NavigationStack(path: $path) {
            content().navigationDestination(for: Route.self) { route in
                // Android's bottom bar belongs to the main screens only.
                screen(route).toolbar(.hidden, for: .tabBar)
            }
        }
        .environment(\.push) { path.append($0) }
    }

    @ViewBuilder private func screen(_ route: Route) -> some View {
        switch route {
        case .element(let key): ElementDetailView(key: key)
        case .table(let table): table.screen
        case .tool(let tool): tool.screen
        case .search: WithElements { ElementSearchView(table: $0) }
        case .account:
            NotPortedView(title: L("account"), icon: "person.crop.circle")
                .navigationTitle(L("account"))
                .navigationBarTitleDisplayMode(.inline)
        case .settings: SettingsView()
        case .pro: ProView().navigationTitle(L("pro_title")).navigationBarTitleDisplayMode(.inline)
        case .favouriteBar: FavouriteBarSettingsView()
        case .cardOrder: CardOrderView()
        case .units: UnitSettingsView()
        case .report: ReportView()
        case .licences: LicencesView()
        case .credits: CreditsView()
        case .about: AboutView()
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
