import AtomicCore
import SwiftUI

/// The first tab: the table, with Android's two buttons over its lower corner.
struct PeriodicTableView: View {
    let table: ElementTable

    @Environment(Entitlements.self) private var entitlements
    @AppStorage(SettingsKey.displayMode) private var modeID = TableDisplayMode.name.id
    @AppStorage(SettingsKey.temperatureUnit) private var temperature = TemperatureUnit.kelvin
    @State private var isChoosingMode = false

    private var mode: TableDisplayMode {
        TableDisplayMode.all.first { $0.id == modeID && (!$0.isPro || entitlements.hasPro) } ?? .name
    }

    var body: some View {
        ZoomableTable(table: table, mode: mode, temperature: temperature)
            .floatingButtons(clearance: 144) {
                Button { isChoosingMode = true } label: {
                    Image(systemName: "line.3.horizontal.decrease").frame(width: 28, height: 28)
                }
                .glassButton()
                .buttonBorderShape(.circle)
                .controlSize(.large)
                .accessibilityLabel(L("display_mode"))
                AskAtomicButton()
            }
            .sheet(isPresented: $isChoosingMode) { DisplayModePanel(table: table, modeID: $modeID, chosen: mode) }
    }
}

/// Android's hover menu: what the tiles show, and a random element.
private struct DisplayModePanel: View {
    let table: ElementTable
    @Binding var modeID: String
    let chosen: TableDisplayMode

    @Environment(AppModel.self) private var model
    @Environment(Entitlements.self) private var entitlements
    @Environment(\.dismiss) private var dismiss
    @Environment(\.push) private var push

    var body: some View {
        List(TableDisplayMode.all) { mode in
            let isLocked = mode.isPro && !entitlements.hasPro
            Button {
                if isLocked { model.tab = .pro } else { modeID = mode.id }
                dismiss()
            } label: {
                HStack {
                    Text(label(mode.labelKey))
                    Spacer()
                    if isLocked {
                        Image(systemName: "lock.fill").accessibilityLabel(L("get_pro_short"))
                    } else if mode == chosen {
                        Image(systemName: "checkmark").foregroundStyle(Color.accentColor)
                    }
                }
            }
            .foregroundStyle(.primary)
            .accessibilityAddTraits(mode == chosen ? .isSelected : [])
        }
        .safeAreaInset(edge: .bottom) {
            Button {
                dismiss()
                if let element = table.elements.randomElement() { push(.element(element.key)) }
            } label: {
                Label(L("random_element"), systemImage: "shuffle")
            }
            .glassButton(isProminent: true)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .padding(.bottom, 8)
        }
        .panel(title: label("display_mode"))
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
                headers
            }
            .frame(
                width: Self.header + tile * CGFloat(PeriodicTableLayout.columns),
                height: Self.header + tile * CGFloat(PeriodicTableLayout.rows),
                alignment: .topLeading
            )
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

    /// The numbers of the periods and groups stay at the edges while the table scrolls beneath them.
    @ViewBuilder private var headers: some View {
        VStack(spacing: 0) {
            ForEach(1...PeriodicTableLayout.periods, id: \.self) { number($0).frame(width: Self.header, height: tile) }
        }
        .background(Color(.systemBackground))
        .offset(y: Self.header)
        .visualEffect { content, space in content.offset(x: max(0, -space.frame(in: .scrollView).minX)) }
        HStack(spacing: 0) {
            ForEach(1...PeriodicTableLayout.columns, id: \.self) { number($0).frame(width: tile, height: Self.header) }
        }
        .background(Color(.systemBackground))
        .offset(x: Self.header)
        .visualEffect { content, space in content.offset(y: max(0, -space.frame(in: .scrollView).minY)) }
        Color(.systemBackground)
            .frame(width: Self.header, height: Self.header)
            .visualEffect { content, space in
                let frame = space.frame(in: .scrollView)
                return content.offset(x: max(0, -frame.minX), y: max(0, -frame.minY))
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
