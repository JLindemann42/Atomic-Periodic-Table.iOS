import AtomicCore
import SwiftUI

/// The tables with a row per element.
private struct ElementList<Detail: View>: View {
    let table: ElementTable
    let route: (Element) -> Route
    /// False for an element the table has nothing about.
    let hasPage: (Element) -> Bool
    @ViewBuilder let detail: (Element) -> Detail
    @State private var query = ""

    var body: some View {
        let elements = table.search(query)
        List(elements) { element in
            NavigationLink(value: route(element)) {
                HStack(spacing: 12) {
                    SymbolBadge(element: element)
                    VStack(alignment: .leading) {
                        Text(element.name)
                        detail(element).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .disabled(!hasPage(element))
        }
        .emptySearch(elements.isEmpty)
        .searchable(text: $query, prompt: L("search"))
        .autocorrectionDisabled()
    }
}

struct IsotopeTableView: View {
    var body: some View {
        WithElements { table in
            ElementList(table: table, route: { .isotopes($0.key) }, hasPage: { !$0.isotopes.isEmpty }) { element in
                Text("\(label("isotopes_title")): \(element.isotopes.count)")
            }
        }
    }
}

struct IonizationTableView: View {
    var body: some View {
        WithElements { table in
            ElementList(
                table: table, route: { .ionization($0.key) }, hasPage: { !$0.ionizationEnergies.isEmpty }
            ) { element in
                Text(element.ionizationEnergies.first ?? "---")
            }
        }
    }
}

struct ElectrochemicalTableView: View {
    @State private var query = ""

    var body: some View {
        WithElements { table in
            let rows = Reference.shared.series.filter {
                matches(query, $0.symbol, $0.element, table.element(key: $0.element)?.name ?? "")
            }
            List(rows, id: \.self) { electrode in
                NavigationLink(value: Route.element(electrode.element)) {
                    LabeledContent {
                        Text(verbatim: "\(electrode.voltage > 0 ? "+" : "")\(electrode.voltage) V").monospacedDigit()
                    } label: {
                        Text(electrode.symbol + ElementFormat.superscripted("^\(electrode.charge)")).font(.headline)
                        Text(table.element(key: electrode.element)?.name ?? electrode.element)
                    }
                }
            }
            .emptySearch(rows.isEmpty)
            .searchable(text: $query, prompt: L("electrochemical_series_search"))
            .autocorrectionDisabled()
        }
    }
}
