import AtomicCore
import SwiftUI

/// The first tab: the table, with Android's two buttons over its lower corner.
struct PeriodicTableView: View {
    let table: ElementTable

    @Environment(Entitlements.self) private var entitlements
    @AppStorage(SettingsKey.displayMode) private var modeID = TableDisplayMode.name.id
    @AppStorage(SettingsKey.temperatureUnit) private var temperature = TemperatureUnit.kelvin
    @State private var isChoosingMode = false
    @Environment(\.pageWidth) private var width

    private var mode: TableDisplayMode {
        TableDisplayMode.all.first { $0.id == modeID && (!$0.isPro || entitlements.hasPro) } ?? .name
    }

    var body: some View {
        ZoomableTable(table: table, mode: mode, temperature: temperature)
            .floatingButtons(clearance: width.hasTwoParts ? 0 : 144, isInRow: width.hasTwoParts) {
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
                if isLocked { model.showPro() } else { modeID = mode.id }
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
            .cardRows()
        }
        .pageSurface()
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

/// The 18 columns, scrolling both ways, with pinch to zoom. A wide window shows all of them at once.
private struct ZoomableTable: View {
    let table: ElementTable
    let mode: TableDisplayMode
    let temperature: TemperatureUnit

    private static let zoomRange: ClosedRange<CGFloat> = 0.4...2
    private static let baseTile: CGFloat = 76
    private static let header: CGFloat = 24
    /// Smaller than this the names cannot be read, and the table scrolls sideways instead.
    #if os(macOS)
    // A pointer is more exact than a finger, and the element pointed at is shown large in the gap.
    private static let smallestTile: CGFloat = 36
    #else
    private static let smallestTile: CGFloat = 52
    #endif
    #if os(macOS)
    /// The gap above the transition metals, which has room for one element in full.
    private static let gap = (column: 2, columns: 10, rows: 3)
    #endif

    @State private var zoom: CGFloat = 1
    @GestureState private var pinch: CGFloat = 1
    @State private var origin = TableOrigin()
    #if os(macOS)
    @State private var focus = TableFocus()
    #endif
    @State private var space = CGSize.zero

    private var tile: CGFloat {
        (fittingTile ?? tallTile) * min(max(zoom * pinch, Self.zoomRange.lowerBound), Self.zoomRange.upperBound)
    }

    /// The size at which the whole table is on screen, unless most of the screen would be left empty.
    private var fittingTile: CGFloat? {
        let byWidth = (space.width - Self.header - 16) / CGFloat(PeriodicTableLayout.columns)
        let byHeight = (space.height - Self.header - 8) / CGFloat(PeriodicTableLayout.rows)
        guard byWidth >= Self.smallestTile, byWidth >= byHeight * 0.6 else { return nil }
        return max(min(byWidth, byHeight), Self.smallestTile)
    }

    /// Where the table scrolls sideways, its rows use the height of a tall screen.
    private var tallTile: CGFloat {
        min(max((space.height - Self.header - 8) / CGFloat(PeriodicTableLayout.rows), Self.baseTile), 96)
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
                        #if os(macOS)
                        .onHover { if $0 { focus.key = element.key } }
                        #endif
                        .offset(place(of: cell))
                    }
                }
                placeholder("57–71", at: PeriodicTableLayout.lanthanoidPlaceholder, .lanthanoid)
                placeholder("89–103", at: PeriodicTableLayout.actinoidPlaceholder, .actinoid)
                // It follows the pointer, so it is the Mac's only.
                #if os(macOS)
                if fittingTile != nil {
                    TableSpotlight(table: table, focus: focus, tile: tile)
                        .padding(tile * 0.14)
                        .frame(width: tile * CGFloat(Self.gap.columns), height: tile * CGFloat(Self.gap.rows))
                        .offset(x: tile * CGFloat(Self.gap.column))
                }
                #endif
            }
            .frame(
                width: tile * CGFloat(PeriodicTableLayout.columns), height: tile * CGFloat(PeriodicTableLayout.rows),
                alignment: .topLeading
            )
            .onGeometryChange(for: CGPoint.self) { $0.frame(in: .global).origin } action: { origin.point = $0 }
            .padding(.trailing, 8)
            // A table that is smaller than the screen is in the middle, right below the numbers.
            .frame(
                minWidth: fittingTile == nil ? nil : max(space.width - Self.header, 0),
                minHeight: max(space.height - Self.header - 8, 0), alignment: fittingTile == nil ? .topLeading : .top
            )
        }
        .defaultScrollAnchor(.topLeading)
        .background(Color(platform: .systemGroupedBackground))
        // The groups' numbers and the navigation bar lie on one sheet of blur, so neither brings its own.
        .withoutEdgeEffect([.top, .leading])
        #if os(iOS)
        .toolbarBackground(.hidden, for: .navigationBar)
        #endif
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
        .onGeometryChange(for: CGSize.self) { $0.size } action: { space = $0 }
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

#if os(macOS)
/// The element under the pointer, or the last one that was. An object, so that only the spotlight is redrawn.
@MainActor @Observable
private final class TableFocus {
    var key: String?
}

/// One element in the table's gap: the one pointed at, or else the one that was opened last.
private struct TableSpotlight: View {
    let table: ElementTable
    let focus: TableFocus
    let tile: CGFloat
    @AppStorage(SettingsKey.lastElement) private var last = "hydrogen"
    @AppStorage(SettingsKey.favouriteBar) private var favourites = FavouriteField.standard
    @Environment(Entitlements.self) private var entitlements

    var body: some View {
        if let element = table.element(key: focus.key ?? last) ?? table.elements.first {
            NavigationLink(value: Route.element(element.key)) { card(element) }
                .buttonStyle(TileButtonStyle())
                .accessibilityIdentifier("spotlight")
        }
    }

    private func card(_ element: Element) -> some View {
        let colour = Color.tile(ElementCategory(number: element.number))
        return HStack(spacing: tile * 0.3) {
            VStack(spacing: 0) {
                Text(verbatim: "\(element.number)").font(.system(size: tile * 0.24, weight: .medium, design: .rounded)).opacity(0.75)
                Text(element.symbol).font(.system(size: tile * 0.85, weight: .semibold, design: .rounded))
            }
            .frame(width: tile * 1.9, height: tile * 1.9)
            .tileSurface(colour, cornerRadius: tile * 0.36)
            VStack(alignment: .leading, spacing: tile * 0.09) {
                Text(element.name).font(.system(size: tile * 0.42, weight: .bold))
                if let group = element[.group] {
                    Text(group).font(.system(size: tile * 0.23, weight: .medium)).foregroundStyle(.secondary)
                }
                HStack(alignment: .top, spacing: tile * 0.35) {
                    ForEach(FavouriteField.shown(in: favourites, hasPro: entitlements.hasPro).prefix(3)) { field in
                        VStack(alignment: .leading, spacing: 1) {
                            Text(field.value(of: element) ?? "---").font(.system(size: tile * 0.23, weight: .semibold))
                            Text(label(field.titleKey)).font(.system(size: tile * 0.18)).foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(.top, tile * 0.08)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            Spacer(minLength: 0)
        }
        .padding(tile * 0.36)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .tileSurface(.elementTile, cornerRadius: tile * 0.4)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}
#endif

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

/// A tile gives a little under the finger, as icons on the Home Screen do, and rises a little under a pointer.
private struct TileButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { Tile(configuration: configuration) }

    private struct Tile: View {
        let configuration: Configuration
        @State private var isPointedAt = false

        var body: some View {
            let scale = configuration.isPressed ? 0.92 : isPointedAt ? 1.06 : 1
            configuration.label
                .scaleEffect(scale)
                .animation(.snappy(duration: 0.2), value: scale)
                .onHover { isPointedAt = $0 }
        }
    }
}

private struct ElementTile: View {
    let element: Element
    let mode: TableDisplayMode
    let temperature: TemperatureUnit
    let size: CGFloat

    #if os(macOS)
    private static let canBePointedAt = true
    #else
    private static let canBePointedAt = false
    #endif

    /// Red to yellow in light and dark mode alike, so the text on it has to stay dark.
    private var scale: Color? {
        mode == .electronegativity ? TableDisplayMode.electronegativityColour(for: element).map { Color(rgb: $0) } : nil
    }

    private var background: Color {
        scale ?? (mode == .groups ? .tile(ElementCategory(number: element.number)) : .elementTile)
    }

    var body: some View {
        let value = mode.text(for: element, temperature: temperature) ?? "---"
        // A name would be too small to read on the tiles of a small window on a Mac.
        let isSymbolOnly = size < 48 && mode == .name && Self.canBePointedAt
        // Sized with the tile and not with Dynamic Type: zooming is how this text is made larger.
        VStack(spacing: 0) {
            Text(verbatim: "\(element.number)")
                .font(.system(size: size * (isSymbolOnly ? 0.2 : 0.14), weight: .medium, design: .rounded))
                .opacity(0.75)
                .frame(maxWidth: .infinity, alignment: .trailing)
            Text(element.symbol)
                .font(.system(size: size * (isSymbolOnly ? 0.42 : 0.33), weight: .semibold, design: .rounded))
                .frame(maxHeight: isSymbolOnly ? .infinity : nil)
            if !isSymbolOnly {
                Text(value)
                    .font(.system(size: size * 0.13, weight: .medium))
                    .opacity(0.75)
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
                    .multilineTextAlignment(.center)
                    .frame(maxHeight: .infinity)
            }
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
