import AtomicCore
import SwiftUI

/// The tables with a row per element, which opens a panel about it.
private struct ElementList<Detail: View>: View {
    let elements: [Element]
    let panel: (Element) -> ElementPanel
    /// False for an element the table has nothing about.
    let hasPanel: (Element) -> Bool
    let prompt: String
    @ViewBuilder let detail: (Element) -> Detail
    @State private var query = ""
    @State private var shown: ElementPanel?

    var body: some View {
        let found = elements.filter { matches(query, $0.name, $0.symbol, "\($0.number)") }
        List(found) { element in
            Button { shown = panel(element) } label: {
                HStack(spacing: 12) {
                    SymbolBadge(element: element)
                    detail(element)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .disabled(!hasPanel(element))
        }
        .emptySearch(found.isEmpty)
        .tableSearch(text: $query, prompt: prompt)
        .sheet(item: $shown) { $0.content }
    }
}

struct IsotopeTableView: View {
    @AppStorage(SettingsKey.isotopeOrder) private var order = ElementOrder.number

    var body: some View {
        WithElements { table in
            ElementList(
                elements: order.sorted(table.elements), panel: { .isotopes($0) }, hasPanel: { !$0.isotopes.isEmpty },
                prompt: L("iso_search_hint")
            ) { element in
                LabeledContent(element.name, value: "\(element.number)")
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Picker(L("ios_reorder"), selection: $order) {
                            ForEach([ElementOrder.alphabetical, .number]) { Text(label($0.titleKey)).tag($0) }
                        }
                    } label: {
                        Label(L("ios_reorder"), image: "ic_sort")
                    }
                }
            }
        }
    }
}

struct IonizationTableView: View {
    var body: some View {
        WithElements { table in
            ElementList(
                elements: table.elements, panel: { .ionization($0) }, hasPanel: { !$0.ionizationEnergies.isEmpty },
                prompt: L("search")
            ) { element in
                LabeledContent {
                    Text(L("view_all"))
                } label: {
                    Text(element.name)
                    Text(element.ionizationEnergies.first ?? "---")
                }
            }
        }
    }
}

struct EmissionTableView: View {
    /// The site has spectra up to californium.
    private static let last = 98

    var body: some View {
        WithElements { table in
            ElementList(
                elements: table.elements.filter { $0.number <= Self.last }, panel: { .emission($0) }, hasPanel: { _ in true },
                prompt: L("search")
            ) { element in
                VStack(alignment: .leading, spacing: 6) {
                    Text(element.name)
                    EmissionLines(element: element).frame(height: 24)
                }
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
            .tableSearch(text: $query, prompt: L("electrochemical_series_search"))
        }
    }
}
