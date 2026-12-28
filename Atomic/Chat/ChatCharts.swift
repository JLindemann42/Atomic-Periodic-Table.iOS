import AtomicCore
import Charts
import SwiftUI

/// The picture that goes with an answer. One that shows numbers names the one that is touched.
struct ChatChart: View {
    let chart: ChatCard.Chart

    var body: some View {
        switch chart {
        case .electronShell(let chart):
            VStack(spacing: 8) {
                ShellDiagram(symbol: chart.symbol, shells: chart.shells).frame(height: 190)
                Text(verbatim: chart.shells.map(String.init).joined(separator: " · ")).chartCaption()
            }
        case .crystal(let chart):
            VStack(spacing: 8) {
                UnitCell(chart: chart).frame(height: 160)
                Text(chart.system).chartCaption()
            }
        case .hazard(let chart): HazardDiamond(chart: chart)
        case .poisson(let chart): PoissonRanges(chart: chart)
        case .ionization(let chart): IonizationSteps(chart: chart)
        case .isotopes(let chart): IsotopeMap(chart: chart)
        case .abundance(let chart): AbundanceBars(chart: chart)
        case .trend(let chart): TrendLine(chart: chart)
        case .heatMap(let chart): HeatMap(chart: chart)
        case .emission(let chart): Spectrum(symbol: chart.symbol)
        }
    }
}

private extension View {
    func chartCaption() -> some View {
        font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center).frame(maxWidth: .infinity)
    }
}

/// The value under the finger or the pointer. Its line is always there, so that the chart does not jump.
private struct Reading: View {
    let text: String?

    var body: some View {
        Text(verbatim: text ?? " ")
            .font(.caption.weight(.semibold))
            .monospacedDigit()
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .trailing)
            .accessibilityHidden(true)
    }
}

/// The range of an axis, with some room beyond the lowest and the highest value.
private func range(of values: [Double], isLogarithmic: Bool) -> ClosedRange<Double> {
    let scaled = values.map { isLogarithmic ? log10(max($0, 1e-30)) : $0 }
    guard let low = scaled.min(), let high = scaled.max() else { return 0...1 }
    let room = high > low ? (high - low) * 0.15 : 0.5
    return isLogarithmic ? pow(10, low - room)...pow(10, high + room) : (low - room)...(high + room)
}

private let referenceLine = StrokeStyle(lineWidth: 1, dash: [3, 3])

// MARK: Drawings

/// A unit cell with its atoms.
private struct UnitCell: View {
    let chart: CrystalChart

    var body: some View {
        Canvas { context, size in
            let points = chart.points.filter { $0.count == 2 }
            let xs = points.map { $0[0] }, ys = points.map { $0[1] }
            guard let left = xs.min(), let right = xs.max(), let top = ys.min(), let bottom = ys.max() else { return }
            let width = max(right - left, 1e-6), height = max(bottom - top, 1e-6)
            let scale = min((size.width - 20) / width, (size.height - 20) / height)
            let spots = points.map {
                CGPoint(
                    x: size.width / 2 + ($0[0] - left - width / 2) * scale,
                    y: size.height / 2 + ($0[1] - top - height / 2) * scale
                )
            }
            for edge in chart.edges where edge.count == 2 && edge.allSatisfy(spots.indices.contains) {
                let line = Path { $0.addLines([spots[edge[0]], spots[edge[1]]]) }
                context.stroke(line, with: .color(.secondary.opacity(0.7)), lineWidth: 1.5)
            }
            for spot in spots {
                let ball = Path(ellipseIn: CGRect(x: spot.x - 5, y: spot.y - 5, width: 10, height: 10))
                context.fill(ball, with: .color(.accentColor))
            }
        }
        .accessibilityElement()
        .accessibilityLabel(chart.system)
    }
}

/// The NFPA 704 diamond in its own colours, with what each field says beside it.
private struct HazardDiamond: View {
    let chart: HazardChart
    private static let side: CGFloat = 46

    var body: some View {
        HStack(spacing: 18) {
            diamond
            VStack(alignment: .leading, spacing: 8) {
                line(0xE5473C, chart.fireText)
                line(0x3F78D8, chart.healthText)
                line(0xF2C12E, chart.reactivityText)
                if !chart.special.isEmpty { line(0xFFFFFF, chart.specialText) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    private var diamond: some View {
        let reach = Self.side * 2 * 2.0.squareRoot()
        return Grid(horizontalSpacing: 0, verticalSpacing: 0) {
            GridRow {
                field(0xE5473C, chart.fire)
                field(0xF2C12E, chart.reactivity)
            }
            GridRow {
                field(0x3F78D8, chart.health)
                field(0xFFFFFF, chart.special)
            }
        }
        .rotationEffect(.degrees(45))
        .frame(width: reach, height: reach)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }

    private func field(_ colour: UInt32, _ value: String) -> some View {
        Text(verbatim: value)
            .font(.system(size: 20, weight: .bold))
            .foregroundStyle(.black)
            .rotationEffect(.degrees(-45))
            .frame(width: Self.side, height: Self.side)
            .background(Color(rgb: colour))
            .border(Color(rgb: 0x3C3C3C), width: 1)
    }

    private func line(_ colour: UInt32, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Rectangle()
                .fill(Color(rgb: colour))
                .overlay { Rectangle().strokeBorder(Color(rgb: 0x3C3C3C), lineWidth: 0.5) }
                .frame(width: 9, height: 9)
                .accessibilityHidden(true)
            Text(text).font(.footnote)
        }
    }
}

/// The lines come from the Atomic site.
private struct Spectrum: View {
    let symbol: String
    @AppStorage(SettingsKey.offline) private var isOffline = false

    var body: some View {
        if isOffline {
            Text(L("go_online_for_emission_lines")).chartCaption()
        } else {
            EmissionLines(symbol: symbol).frame(height: 72)
        }
    }
}

// MARK: Charts

/// The element's ratio over the ranges of common materials. No stable material goes past the line at 0.5.
private struct PoissonRanges: View {
    let chart: PoissonChart

    var body: some View {
        Chart {
            ForEach(Array(chart.rows.enumerated()), id: \.offset) { index, row in
                let name = PlottableValue.value(label("poissons_ratio"), row.label)
                if row.high > row.low {
                    BarMark(
                        xStart: .value(label("poissons_ratio"), row.low), xEnd: .value(label("poissons_ratio"), row.high),
                        y: name, height: 12
                    )
                    .foregroundStyle(index == 0 ? Color.accentColor : Color.secondary.opacity(0.4))
                    .cornerRadius(4)
                } else {
                    PointMark(x: .value(label("poissons_ratio"), row.low), y: name)
                        .foregroundStyle(Color.accentColor)
                        .symbolSize(90)
                }
            }
            if (chart.min...chart.max).contains(0.5) {
                RuleMark(x: .value(label("poissons_ratio"), 0.5)).lineStyle(referenceLine).foregroundStyle(Color.secondary)
            }
        }
        .chartXScale(domain: chart.min...chart.max)
        .chartYAxis { AxisMarks(preset: .aligned, position: .leading) { AxisValueLabel() } }
        .frame(height: CGFloat(chart.rows.count) * 30 + 24)
    }
}

/// The energy that each further electron takes, with a line where a shell has been emptied.
private struct IonizationSteps: View {
    let chart: IonizationChart
    @State private var picked: Double?

    private var step: IonizationChart.Step? {
        picked.flatMap { x in chart.steps.min { abs(Double($0.order) - x) < abs(Double($1.order) - x) } }
    }

    var body: some View {
        VStack(spacing: 4) {
            Reading(text: step.map { "\($0.order): \($0.label)" })
            Chart {
                ForEach(chart.closedShells.filter { $0 < chart.steps.count }, id: \.self) { order in
                    RuleMark(x: .value(label("element_electrons"), Double(order) + 0.5)).lineStyle(referenceLine).foregroundStyle(Color.secondary)
                }
                ForEach(chart.steps, id: \.order) { step in
                    LineMark(x: .value(label("element_electrons"), Double(step.order)), y: .value(label("table_ionization"), step.value))
                        .lineStyle(StrokeStyle(lineWidth: 2, lineJoin: .round))
                    PointMark(x: .value(label("element_electrons"), Double(step.order)), y: .value(label("table_ionization"), step.value))
                        .symbolSize(step.order == self.step?.order ? 110 : chart.steps.count > 30 ? 16 : 40)
                }
            }
            .foregroundStyle(Color.accentColor)
            .chartXScale(domain: 0.5...Double(max(chart.steps.count, 1)) + 0.5)
            .chartYScale(
                domain: range(of: chart.steps.map(\.value), isLogarithmic: chart.isLogarithmic),
                type: chart.isLogarithmic ? .log : .linear
            )
            .chartYAxisLabel("eV")
            .chartXSelection(value: $picked)
            .frame(height: 190)
        }
    }
}

/// The kinds of decay that are told apart. The rarer ones share a sign, because more colours than these are hard to
/// tell from each other, and each kind has a shape of its own besides.
private enum DecayKind: String, CaseIterable {
    case stable = "Stable", alpha = "Alpha", betaMinus = "BetaMinus", betaPlus = "BetaPlusEc", other = "Other"

    init(_ name: String) { self = DecayKind(rawValue: name) ?? .other }

    var title: String {
        switch self {
        case .stable: L("ai_stable_label")
        case .alpha: L("decay_alpha")
        case .betaMinus: L("decay_beta_minus")
        case .betaPlus: L("decay_beta_plus")
        case .other: L("ios_other")
        }
    }

    var shape: BasicChartSymbolShape {
        switch self {
        case .stable: .circle
        case .alpha: .square
        case .betaMinus: .triangle
        case .betaPlus: .diamond
        case .other: .cross
        }
    }

    /// Checked for colour blindness against the card, in light and in dark.
    var colour: Color {
        switch self {
        case .stable: .adaptive(light: 0x00B894, dark: 0x00A888)
        case .alpha: .adaptive(light: 0xEC4647, dark: 0xE0484A)
        case .betaMinus: .adaptive(light: 0x257DE0, dark: 0x338CED)
        case .betaPlus: .adaptive(light: 0xF2A600, dark: 0xD28E05)
        case .other: .secondary
        }
    }
}

/// How long each isotope lasts, by its mass. The stable ones are at the top.
private struct IsotopeMap: View {
    let chart: IsotopeChart
    @State private var picked: Double?

    private var forever: Double { chart.high + max(chart.high - chart.low, 1) * 0.12 }

    private var isotope: IsotopeChart.Isotope? {
        picked.flatMap { x in chart.isotopes.min { abs(Double($0.mass) - x) < abs(Double($1.mass) - x) } }
    }

    private var masses: ClosedRange<Double> {
        let masses = chart.isotopes.map { Double($0.mass) }
        return (masses.min() ?? 0) - 1...(masses.max() ?? 0) + 1
    }

    private var kinds: [DecayKind] {
        let present = Set(chart.isotopes.map { DecayKind($0.decay) })
        return DecayKind.allCases.filter(present.contains)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Reading(text: isotope.map { "\($0.name): \($0.label)" })
            Chart {
                ForEach(Array(chart.isotopes.enumerated()), id: \.offset) { _, isotope in
                    let kind = DecayKind(isotope.decay)
                    PointMark(
                        x: .value(label("atomic_mass"), Double(isotope.mass)),
                        y: .value(label("iso_half_life_colon"), isotope.halfLife ?? forever)
                    )
                    .foregroundStyle(kind.colour)
                    .symbol(kind.shape)
                    .symbolSize(isotope.name == self.isotope?.name ? 130 : 45)
                    .accessibilityLabel(isotope.name)
                    .accessibilityValue(isotope.label)
                }
            }
            .chartXScale(domain: masses)
            .chartYScale(domain: chart.low...forever + 0.5)
            .chartYAxis {
                AxisMarks(position: .leading, values: chart.ticks.map(\.at) + (kinds.contains(.stable) ? [forever] : [])) { mark in
                    AxisGridLine()
                    AxisValueLabel { Text(verbatim: tick(mark.as(Double.self))) }
                }
            }
            .chartXSelection(value: $picked)
            .frame(height: 210)
            legend
        }
    }

    private func tick(_ value: Double?) -> String {
        guard let value else { return "" }
        return chart.ticks.first { abs($0.at - value) < 0.001 }?.label ?? "∞"
    }

    private var legend: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), alignment: .leading)], alignment: .leading, spacing: 5) {
            ForEach(kinds, id: \.self) { kind in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    kind.shape.fill(kind.colour).frame(width: 9, height: 9)
                    Text(kind.title).font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// How common the element is in different places, each group in a unit of its own.
private struct AbundanceBars: View {
    let chart: AbundanceChart

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(chart.groups.enumerated()), id: \.offset) { index, group in
                Text(group.unit).font(.caption2).foregroundStyle(.secondary).padding(.top, index > 0 ? 6 : 0)
                ForEach(Array(group.bars.enumerated()), id: \.offset) { _, bar in
                    // The names are sentences, too long to stand beside the bars.
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(bar.label)
                            Spacer(minLength: 8)
                            Text(verbatim: ElementFormat.superscripted(bar.value)).monospacedDigit().foregroundStyle(.secondary)
                        }
                        .font(.caption)
                        line(bar.share)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            Text(L("ai_abundance_caption")).font(.caption2).foregroundStyle(.secondary)
        }
    }

    @ViewBuilder private func line(_ share: Double?) -> some View {
        GeometryReader { space in
            let end = UnevenRoundedRectangle(bottomTrailingRadius: 4, topTrailingRadius: 4)
            if let share {
                end.fill(Color.accentColor).frame(width: max(space.size.width * share, 2))
            } else {
                // A trace: there, but too little to measure.
                end.stroke(.secondary, style: referenceLine).frame(width: 14)
            }
        }
        .frame(height: 10)
        .accessibilityHidden(true)
    }
}

/// A property along a group, a period or a series, in the order of the atomic numbers.
private struct TrendLine: View {
    let chart: TrendChart
    @State private var picked: Double?

    private var values: [Double] { chart.points.map(\.value) }

    private var index: Int? { picked.map { min(max(Int($0.rounded()), 0), chart.points.count - 1) } }

    /// The ends and the extremes carry their values, and the others show theirs when touched.
    private var labelled: Set<Int> {
        var places: Set = [0, chart.points.count - 1]
        if let low = values.min(), let place = values.firstIndex(of: low) { places.insert(place) }
        if let high = values.max(), let place = values.firstIndex(of: high) { places.insert(place) }
        return places
    }

    var body: some View {
        let stride = chart.points.count > 12 ? 2 : 1
        VStack(spacing: 4) {
            Reading(text: index.map { "\(chart.points[$0].symbol): \(chart.points[$0].label)" })
            Chart {
                ForEach(Array(chart.points.enumerated()), id: \.offset) { place, point in
                    LineMark(x: .value(label("atomic_number_label"), Double(place)), y: .value("y", point.value))
                        .lineStyle(StrokeStyle(lineWidth: 2, lineJoin: .round))
                    PointMark(x: .value(label("atomic_number_label"), Double(place)), y: .value("y", point.value))
                        .symbolSize(place == index ? 110 : 45)
                        .annotation(position: point.value == values.min() ? .bottom : .top, spacing: 3) {
                            if labelled.contains(place) {
                                Text(verbatim: point.label).font(.caption2).monospacedDigit().foregroundStyle(Color.primary)
                            }
                        }
                        .accessibilityLabel(point.symbol)
                        .accessibilityValue(point.label)
                }
            }
            .foregroundStyle(Color.accentColor)
            .chartXScale(domain: -0.6...Double(chart.points.count) - 0.4)
            .chartYScale(domain: range(of: values, isLogarithmic: chart.isLogarithmic), type: chart.isLogarithmic ? .log : .linear)
            .chartYAxis(.hidden)
            .chartXAxis {
                AxisMarks(values: Swift.stride(from: 0, to: chart.points.count, by: stride).map(Double.init)) { mark in
                    if let place = mark.as(Double.self).map({ Int($0) }), chart.points.indices.contains(place) {
                        AxisValueLabel(anchor: .top) { Text(verbatim: chart.points[place].symbol) }
                    }
                }
            }
            .chartXSelection(value: $picked)
            .frame(height: 180)
        }
    }
}

/// A property over the whole table: the darker, the higher. An outline is an element without a value.
private struct HeatMap: View {
    let chart: HeatMapChart
    @State private var picked: String?

    /// The two rows at the bottom stand a little apart, as in the table.
    private static let gap: CGFloat = 0.5
    private static let shape: CGFloat = 18 / 9.5

    private var cell: HeatMapChart.Cell? { chart.cells.first { $0.key == picked } }

    private static func frame(of cell: HeatMapChart.Cell, side: CGFloat) -> CGRect {
        CGRect(
            x: CGFloat(cell.column - 1) * side, y: (CGFloat(cell.row - 1) + (cell.row > 7 ? gap : 0)) * side,
            width: side, height: side
        )
    }

    private static func strength(_ share: Double) -> Double { 0.16 + 0.84 * share }

    var body: some View {
        VStack(spacing: 8) {
            Reading(text: cell.map { "\($0.symbol): \($0.share == nil ? "---" : $0.label)" })
            GeometryReader { space in
                let side = space.size.width / 18
                Canvas { context, _ in
                    for cell in chart.cells {
                        let box = Path(roundedRect: Self.frame(of: cell, side: side).insetBy(dx: 1, dy: 1), cornerRadius: 2)
                        if let share = cell.share {
                            context.fill(box, with: .color(.accentColor.opacity(Self.strength(share))))
                        } else {
                            context.stroke(box, with: .color(.secondary.opacity(0.35)), lineWidth: 0.75)
                        }
                        if cell.key == picked { context.stroke(box, with: .color(.primary), lineWidth: 2) }
                    }
                }
                .contentShape(.rect)
                .gesture(
                    SpatialTapGesture().onEnded { tap in
                        picked = chart.cells.first { Self.frame(of: $0, side: side).contains(tap.location) }?.key
                    }
                )
                #if os(macOS)
                .onContinuousHover { phase in
                    if case .active(let spot) = phase {
                        picked = chart.cells.first { Self.frame(of: $0, side: side).contains(spot) }?.key
                    }
                }
                #endif
            }
            .aspectRatio(Self.shape, contentMode: .fit)
            HStack(spacing: 8) {
                Text(verbatim: chart.min)
                LinearGradient(
                    colors: [Color.accentColor.opacity(Self.strength(0)), Color.accentColor], startPoint: .leading, endPoint: .trailing
                )
                .frame(width: 90, height: 8)
                .clipShape(.capsule)
                Text(verbatim: chart.max)
                Spacer(minLength: 0)
            }
            .font(.caption)
            .monospacedDigit()
            .foregroundStyle(.secondary)
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement()
        .accessibilityLabel("\(chart.min) – \(chart.max)")
    }
}
