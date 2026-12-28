import AtomicCore
import SwiftUI

struct RootView: View {
    var body: some View {
        TabView {
            TabStack { WithElements { PeriodicTableView(table: $0) } }
                .tabItem { Label(L("app_name"), systemImage: "square.grid.3x3.fill") }
            TabStack { TablesView() }
                .tabItem { Label(L("Tables"), systemImage: "tablecells") }
            TabStack { ToolsView() }
                .tabItem { Label(L("tools"), systemImage: "wrench.and.screwdriver") }
        }
    }
}

/// Shows its content once the element data is loaded.
struct WithElements<Content: View>: View {
    @Environment(AppModel.self) private var model
    @ViewBuilder let content: (ElementTable) -> Content

    var body: some View {
        switch model.state {
        case .loading: ProgressView()
        case .ready(let table): content(table)
        case .failed(let message): ContentUnavailableView(message, systemImage: "exclamationmark.triangle")
        }
    }
}

struct WithElement<Content: View>: View {
    let key: String
    @ViewBuilder let content: (Element) -> Content

    var body: some View {
        WithElements { table in
            if let element = table.element(key: key) { content(element) }
        }
    }
}
