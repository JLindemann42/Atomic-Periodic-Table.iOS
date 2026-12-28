import SwiftUI

/// Every screen that is pushed, so that any tab can open any of them.
enum Route: Hashable {
    /// By the element's key.
    case element(String)
    case isotopes(String)
    case ionization(String)
    case table(ReferenceTable)
    case tool(Tool)
    case settings
    case pro
}

/// A tab's navigation stack. Its content gets the elements once they are loaded.
struct TabStack<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        NavigationStack {
            content().navigationDestination(for: Route.self) { route in
                switch route {
                case .element(let key): ElementDetailView(key: key)
                case .isotopes(let key): WithElement(key: key) { IsotopeListView(element: $0) }
                case .ionization(let key): WithElement(key: key) { IonizationDetailView(element: $0) }
                case .table(let table): table.screen
                case .tool(let tool): tool.screen
                case .settings: SettingsView()
                case .pro: ProView()
                }
            }
        }
    }
}
