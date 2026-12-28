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
                    Icon("ic_filter", size: 28)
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
                        Icon("ic_lock", size: 20).accessibilityHidden(false).accessibilityLabel(L("get_pro_short"))
                    } else if mode == chosen {
                        Image(systemName: "checkmark").foregroundStyle(Color.accentColor)
                    }
                }
            }
            .foregroundStyle(.primary)
            .accessibilityAddTraits(mode == chosen ? .isSelected : [])
        }
        .bottomBar {
            Button {
                dismiss()
                if let element = table.elements.randomElement() {
                    Usage.count(.randomElements)
                    push(.element(element.key))
                }
            } label: {
                Label { Text(L("random_element")) } icon: { Icon("ic_random") }.frame(maxWidth: .infinity)
            }
            .glassButton(isProminent: true)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .padding(.horizontal)
            .padding(.vertical, 8)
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
    @State private var origin = TableOrigin()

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
                        .buttonStyle(TileButtonStyle())
                        .offset(place(of: cell))
                    }
                }
                placeholder("57–71", at: PeriodicTableLayout.lanthanoidPlaceholder, .lanthanoid)
                placeholder("89–103", at: PeriodicTableLayout.actinoidPlaceholder, .actinoid)
            }
            .frame(
                width: tile * CGFloat(PeriodicTableLayout.columns), height: tile * CGFloat(PeriodicTableLayout.rows),
                alignment: .topLeading
            )
            .onGeometryChange(for: CGPoint.self) { $0.frame(in: .global).origin } action: { origin.point = $0 }
            .padding(.trailing, 8)
        }
        .defaultScrollAnchor(.topLeading)
        .background(Color(.systemGroupedBackground))
        // The groups' numbers and the navigation bar lie on one sheet of blur, so neither brings its own.
        .withoutEdgeEffect([.top, .leading])
        .toolbarBackground(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .leading, spacing: 0) {
            NumberStrip(axis: .vertical, count: PeriodicTableLayout.periods, tile: tile, origin: origin)
                .frame(width: Self.header)
                .background { TableBarBackground(axis: .vertical, origin: origin) }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            NumberStrip(axis: .horizontal, count: PeriodicTableLayout.columns, tile: tile, origin: origin)
                .frame(height: Self.header)
                .padding(.leading, Self.header)
                .background { TableBarBackground(axis: .horizontal, origin: origin) }
        }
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

    private func place(of cell: PeriodicTableLayout.Cell) -> CGSize {
        CGSize(width: tile * CGFloat(cell.column), height: tile * CGFloat(cell.row))
    }

    private func placeholder(_ range: String, at cell: PeriodicTableLayout.Cell, _ category: ElementCategory) -> some View {
        Text(verbatim: range)
            .font(.system(size: tile * 0.17, weight: .medium, design: .rounded))
            .foregroundStyle(.secondary)
            .frame(width: tile * 0.92, height: tile * 0.92)
            .tileSurface(.tile(category).opacity(0.5), cornerRadius: tile * 0.2)
            .frame(width: tile, height: tile)
            .offset(place(of: cell))
            .accessibilityHidden(true)
    }
}

/// Where the table's corner is on the screen. An object, so that scrolling redraws the numbers and not the tiles.
@MainActor @Observable
private final class TableOrigin {
    var point = CGPoint.zero
}

/// The numbers of the groups or the periods, which follow the table along one axis and stay put along the other.
private struct NumberStrip: View {
    let axis: Axis
    let count: Int
    let tile: CGFloat
    let origin: TableOrigin

    var body: some View {
        GeometryReader { space in
            let place = space.frame(in: .global).origin
            let isHorizontal = axis == .horizontal
            let layout = isHorizontal ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))
            layout {
                ForEach(1...count, id: \.self) { number in
                    Text(verbatim: "\(number)")
                        .font(.system(.caption, design: .rounded, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(
                            width: isHorizontal ? tile : space.size.width,
                            height: isHorizontal ? space.size.height : tile
                        )
                }
            }
            .offset(
                x: isHorizontal ? origin.point.x - place.x : 0, y: isHorizontal ? 0 : origin.point.y - place.y
            )
        }
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The blur behind a strip of numbers, on to the screen's edge. It appears once the table is beneath it.
private struct TableBarBackground: View {
    let axis: Axis
    let origin: TableOrigin

    var body: some View {
        GeometryReader { space in
            let bar = space.frame(in: .global)
            let covered = axis == .horizontal ? bar.maxY - origin.point.y : bar.maxX - origin.point.x
            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea(edges: axis == .horizontal ? [.top, .horizontal] : [.leading, .bottom])
                .opacity(min(max(covered / 12, 0), 1))
        }
        .allowsHitTesting(false)
    }
}

/// A tile gives a little under the finger, as icons on the Home Screen do.
private struct TileButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(.snappy(duration: 0.2), value: configuration.isPressed)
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
                .font(.system(size: size * 0.14, weight: .medium, design: .rounded))
                .opacity(0.75)
                .frame(maxWidth: .infinity, alignment: .trailing)
            Text(element.symbol).font(.system(size: size * 0.33, weight: .semibold, design: .rounded))
            Text(value)
                .font(.system(size: size * 0.13, weight: .medium))
                .opacity(0.75)
                .lineLimit(2)
                .minimumScaleFactor(0.6)
                .multilineTextAlignment(.center)
                .frame(maxHeight: .infinity)
        }
        .padding(size * 0.08)
        .foregroundStyle(scale == nil ? Color.primary : .black)
        .frame(width: size * 0.92, height: size * 0.92)
        .tileSurface(background, cornerRadius: size * 0.2)
        .frame(width: size, height: size)
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(mode == .name ? element.name : "\(element.name), \(value)")
    }
}
