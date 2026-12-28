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
        RowList(found, id: \.key) { element in
            hasPanel(element) ? .action { shown = panel(element) } : .none
        } row: { element in
            HStack(spacing: 12) {
                SymbolBadge(element: element)
                detail(element)
            }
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
                TableRow(title: element.name, value: "\(element.number)")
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
                TableRow(title: element.name, subtitle: element.ionizationEnergies.first ?? "---", value: L("view_all"))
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
                    EmissionLines(symbol: element.symbol).frame(height: 24)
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
            RowList(rows, id: \.self) { .route(.element($0.element)) } row: { electrode in
                TableRow(
                    title: electrode.symbol + ElementFormat.superscripted("^\(electrode.charge)"),
                    subtitle: table.element(key: electrode.element)?.name ?? electrode.element,
                    value: "\(electrode.voltage > 0 ? "+" : "")\(electrode.voltage) V"
                )
            }
            .emptySearch(rows.isEmpty)
            .tableSearch(text: $query, prompt: L("electrochemical_series_search"))
        }
    }
}
