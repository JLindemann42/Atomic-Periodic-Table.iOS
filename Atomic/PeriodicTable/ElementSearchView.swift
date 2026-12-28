import AtomicCore
import SwiftUI

enum ElementOrder: String, CaseIterable, Identifiable {
    case number, electronegativity, alphabetical

    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .number: "element_number"
        case .electronegativity: "electronegativity"
        case .alphabetical: "alphabetical"
        }
    }

    func sorted(_ elements: [Element]) -> [Element] {
        switch self {
        // As the search ranks them, which without a query is by number.
        case .number: elements
        case .electronegativity:
            elements.sorted { (Self.electronegativity(of: $0) ?? -1) > (Self.electronegativity(of: $1) ?? -1) }
        case .alphabetical: elements.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        }
    }

    private static func electronegativity(of element: Element) -> Double? {
        element[.electronegativity].flatMap { Double($0) }
    }
}

struct ElementSearchView: View {
    let table: ElementTable

    @AppStorage(SettingsKey.searchOrder) private var order = ElementOrder.number
    @State private var query = ""
    @State private var isSearching = true

    var body: some View {
        let results = order.sorted(table.search(query))
        List(results) { element in
            NavigationLink(value: Route.element(element.key)) {
                HStack(spacing: 12) {
                    SymbolBadge(element: element)
                    VStack(alignment: .leading) {
                        Text(element.name)
                        Text(caption(of: element)).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .listStyle(.plain)
        .emptySearch(results.isEmpty)
        .searchable(
            text: $query, isPresented: $isSearching, placement: .navigationBarDrawer(displayMode: .always),
            prompt: L("search_elements")
        )
        // A search is one that was typed for, however many letters it took.
        .onChange(of: query.isEmpty) { _, isEmpty in if !isEmpty { Usage.count(.searches) } }
        .searchScopes($order, activation: .onSearchPresentation) {
            ForEach(ElementOrder.allCases) { Text(label($0.titleKey)).tag($0) }
        }
        .autocorrectionDisabled()
        .navigationTitle(L("search"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func caption(of element: Element) -> String {
        order == .electronegativity
            ? "\(label("electronegativity")): \(element[.electronegativity] ?? "---")" : "\(element.number)"
    }
}
