import AtomicCore
import SwiftUI

/// The first tab: the table, what its tiles show, and search.
struct PeriodicTableView: View {
    let table: ElementTable

    @Environment(Entitlements.self) private var entitlements
    @AppStorage(SettingsKey.displayMode) private var modeID = TableDisplayMode.name.id
    @AppStorage(SettingsKey.temperatureUnit) private var temperature = TemperatureUnit.kelvin
    @State private var query = ""
    @State private var randomKey: String?

    private var modes: [TableDisplayMode] { TableDisplayMode.all.filter { !$0.isPro || entitlements.hasPro } }
    private var mode: TableDisplayMode { modes.first { $0.id == modeID } ?? .name }

    var body: some View {
        Group {
            if query.isEmpty {
                ZoomableTable(table: table, mode: mode, temperature: temperature)
            } else {
                let results = table.search(query)
                List(results) { ElementRow(element: $0) }
                    .listStyle(.plain)
                    .emptySearch(results.isEmpty)
            }
        }
        .navigationTitle(L("app_name"))
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, prompt: L("search"))
        .autocorrectionDisabled()
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button(L("random_element"), systemImage: "shuffle") { randomKey = table.elements.randomElement()?.key }
                Menu(L("display_mode"), systemImage: "line.3.horizontal.decrease.circle") {
                    Picker(L("display_mode"), selection: $modeID) {
                        ForEach(modes) { Text(label($0.labelKey)).tag($0.id) }
                    }
                }
                NavigationLink(value: Route.settings) { Label(L("settings"), systemImage: "gearshape") }
            }
        }
        .navigationDestination(item: $randomKey) { ElementDetailView(key: $0) }
    }
}

struct ElementRow: View {
    let element: Element

    var body: some View {
        NavigationLink(value: Route.element(element.key)) {
            HStack(spacing: 12) {
                SymbolBadge(element: element)
                VStack(alignment: .leading) {
                    Text(element.name)
                    Text("\(element.number)").font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }
}

/// The 18 columns, scrolling both ways, with pinch to zoom.
private struct ZoomableTable: View {
    let table: ElementTable
    let mode: TableDisplayMode
    let temperature: TemperatureUnit

    private static let zoomRange: ClosedRange<CGFloat> = 0.4...2
    private static let baseTile: CGFloat = 76
    private static let header: CGFloat = 24

    @State private var zoom: CGFloat = 1
    @GestureState private var pinch: CGFloat = 1

    private var tile: CGFloat {
        Self.baseTile * min(max(zoom * pinch, Self.zoomRange.lowerBound), Self.zoomRange.upperBound)
    }

    var body: some View {
        ScrollView([.horizontal, .vertical]) {
            ZStack(alignment: .topLeading) {
                headers
                ForEach(table.elements) { element in
                    if let cell = PeriodicTableLayout.cell(number: element.number) {
                        NavigationLink(value: Route.element(element.key)) {
                            ElementTile(element: element, mode: mode, temperature: temperature, size: tile)
                        }
                        .buttonStyle(.plain)
                        .offset(origin(of: cell))
                    }
                }
                placeholder("57–71", at: PeriodicTableLayout.lanthanoidPlaceholder, .lanthanoid)
                placeholder("89–103", at: PeriodicTableLayout.actinoidPlaceholder, .actinoid)
            }
            .frame(
                width: Self.header + tile * CGFloat(PeriodicTableLayout.columns),
                height: Self.header + tile * CGFloat(PeriodicTableLayout.rows),
                alignment: .topLeading
            )
            .padding(8)
        }
        .defaultScrollAnchor(.topLeading)
        // Hydrogen is at the left in every language.
        .environment(\.layoutDirection, .leftToRight)
        .simultaneousGesture(
            MagnifyGesture()
                .updating($pinch) { value, pinch, _ in pinch = value.magnification }
                .onEnded { value in
                    zoom = min(max(zoom * value.magnification, Self.zoomRange.lowerBound), Self.zoomRange.upperBound)
                }
        )
    }

    private func origin(of cell: PeriodicTableLayout.Cell) -> CGSize {
        CGSize(width: Self.header + tile * CGFloat(cell.column), height: Self.header + tile * CGFloat(cell.row))
    }

    @ViewBuilder private var headers: some View {
        ForEach(0..<PeriodicTableLayout.columns, id: \.self) { column in
            number(column + 1)
                .frame(width: tile, height: Self.header)
                .offset(x: Self.header + tile * CGFloat(column))
        }
        ForEach(0..<PeriodicTableLayout.periods, id: \.self) { row in
            number(row + 1)
                .frame(width: Self.header, height: tile)
                .offset(y: Self.header + tile * CGFloat(row))
        }
    }

    private func number(_ value: Int) -> some View {
        Text(verbatim: "\(value)").font(.caption).foregroundStyle(.secondary).accessibilityHidden(true)
    }

    private func placeholder(_ range: String, at cell: PeriodicTableLayout.Cell, _ category: ElementCategory) -> some View {
        Text(verbatim: range)
            .font(.system(size: tile * 0.17))
            .frame(width: tile * 0.92, height: tile * 0.92)
            .background(Color.tile(category).opacity(0.5), in: .rect(cornerRadius: tile * 0.14))
            .frame(width: tile, height: tile)
            .offset(origin(of: cell))
            .accessibilityHidden(true)
    }
}

private struct ElementTile: View {
    let element: Element
    let mode: TableDisplayMode
    let temperature: TemperatureUnit
    let size: CGFloat

    /// Red to yellow in light and dark mode alike, so the text on it has to stay dark.
    private var scale: Color? {
        mode == .electronegativity ? TableDisplayMode.electronegativityColour(for: element).map { Color(rgb: $0) } : nil
    }

    private var background: Color {
        scale ?? (mode == .groups ? .tile(ElementCategory(number: element.number)) : .elementTile)
    }

    var body: some View {
        let value = mode.text(for: element, temperature: temperature) ?? "---"
        // Sized with the tile and not with Dynamic Type: zooming is how this text is made larger.
        VStack(spacing: 0) {
            Text(verbatim: "\(element.number)")
                .font(.system(size: size * 0.14))
                .frame(maxWidth: .infinity, alignment: .trailing)
            Text(element.symbol).font(.system(size: size * 0.32, weight: .medium))
            Text(value)
                .font(.system(size: size * 0.13))
                .lineLimit(2)
                .minimumScaleFactor(0.6)
                .multilineTextAlignment(.center)
                .frame(maxHeight: .infinity)
        }
        .padding(size * 0.06)
        .foregroundStyle(scale == nil ? Color.primary : .black)
        .frame(width: size * 0.92, height: size * 0.92)
        .background(background, in: .rect(cornerRadius: size * 0.14))
        .frame(width: size, height: size)
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(mode == .name ? element.name : "\(element.name), \(value)")
    }
}
