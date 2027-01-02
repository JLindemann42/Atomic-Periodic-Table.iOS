import AtomicCore
import SwiftUI

/// The table of nuclides: protons to the right, neutrons down. A square opens its element's isotopes.
struct NuclideTableView: View {
    @State private var panel: ElementPanel?
    @State private var isHelpShown = false

    var body: some View {
        WithElements { table in
            NuclideChart(nuclides: Nuclide.all(in: table)) { nuclide in
                if let element = table.element(number: nuclide.protons) { panel = .isotopes(element) }
            }
            .ignoresSafeArea(edges: [.horizontal, .bottom])
            .accessibilityElement()
            .accessibilityLabel(L("table_nuclide_text"))
        }
        .background(Color(platform: .pageBackground))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { isHelpShown = true } label: { Label(L("decay_info_fab"), image: "ic_info") }
            }
        }
        .sheet(item: $panel) { $0.content }
        .sheet(isPresented: $isHelpShown) { DecayLegend() }
    }
}

private struct DecayLegend: View {
    var body: some View {
        List(DecayMode.allCases, id: \.self) { mode in
            HStack(spacing: 12) {
                Text(mode.symbol)
                    .font(.system(.footnote, design: .rounded, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .foregroundStyle(mode.isDark ? .white : .black)
                    .frame(width: 44, height: 44)
                    .background(Color(rgb: mode.colour), in: .rect(cornerRadius: 8))
                    .accessibilityHidden(true)
                Text(name(of: mode))
            }
            .cardRows()
        }
        .pageSurface()
        .panel(title: L("decay_info_fab"))
    }

    private func name(of mode: DecayMode) -> String {
        switch mode {
        case .stable: L("ai_nfpa_instability_0")
        case .alpha: L("decay_alpha")
        case .betaMinus: L("decay_beta_minus")
        case .doubleBetaMinus: "2 × \(L("decay_beta_minus"))"
        case .betaPlus: L("decay_beta_plus")
        case .electronCapture: L("decay_electron_capture")
        case .proton: L("decay_proton_emission")
        case .doubleProton: "2 × \(L("decay_proton_emission"))"
        case .tripleProton: "3 × \(L("decay_proton_emission"))"
        case .neutron: L("decay_neutron_emission")
        case .doubleNeutron: "2 × \(L("decay_neutron_emission"))"
        case .fission: L("decay_spontaneous_fission")
        }
    }
}

/// Three thousand squares, far too many for a view each, so they are drawn, and only those on screen. Also from
/// background threads, so it only reads what it was made with.
private struct NuclideBoard: Sendable {
    /// A square large enough to tap.
    static let side: CGFloat = 44

    private struct Place: Hashable {
        let column: Int
        let row: Int
    }

    let size: CGSize
    private let places: [Place: Nuclide]

    init(nuclides: [Nuclide]) {
        places = Dictionary(
            nuclides.map { (Place(column: $0.protons, row: $0.neutrons), $0) }, uniquingKeysWith: { first, _ in first }
        )
        let columns = (nuclides.map(\.protons).max() ?? 0) + 2
        let rows = (nuclides.map(\.neutrons).max() ?? 0) + 2
        size = CGSize(width: CGFloat(columns) * Self.side, height: CGFloat(rows) * Self.side)
    }

    func nuclide(at point: CGPoint) -> Nuclide? {
        places[Place(column: Int(point.x / Self.side), row: Int(point.y / Self.side))]
    }

    /// - Parameter isDetailed: false when a square is a few points wide, and its text would be a blur.
    func draw(_ area: CGRect, in context: CGContext, isDetailed: Bool) {
        let side = Self.side
        for row in Int(max(area.minY, 0) / side)...Int(max(area.maxY, 0) / side) {
            for column in Int(max(area.minX, 0) / side)...Int(max(area.maxX, 0) / side) {
                guard let nuclide = places[Place(column: column, row: row)] else { continue }
                let square = CGRect(x: CGFloat(column) * side, y: CGFloat(row) * side, width: side, height: side)
                context.setFillColor(PlatformColor(rgb: nuclide.decay.colour).cgColor)
                context.addPath(CGPath(
                    roundedRect: square.insetBy(dx: 1, dy: 1), cornerWidth: 6, cornerHeight: 6, transform: nil
                ))
                context.fillPath()
                guard isDetailed else { continue }
                let colour = nuclide.decay.isDark ? PlatformColor.white : PlatformColor.black
                write("\(nuclide.massNumber)", size: 9, colour: colour.withAlphaComponent(0.8), at: square.minY + 4, in: square)
                write(nuclide.symbol, size: 15, weight: .semibold, colour: colour, at: square.minY + 12, in: square)
                write(nuclide.decayText, size: 8, colour: colour.withAlphaComponent(0.8), at: square.maxY - 13, in: square)
            }
        }
    }

    private func write(
        _ text: String, size: CGFloat, weight: PlatformFont.Weight = .medium, colour: PlatformColor, at top: CGFloat,
        in square: CGRect
    ) {
        let string = NSAttributedString(
            string: text, attributes: [.font: PlatformFont.systemFont(ofSize: size, weight: weight), .foregroundColor: colour]
        )
        let width = string.size().width
        let room = square.width - 4
        string.draw(
            with: CGRect(x: square.midX - min(width, room) / 2, y: top, width: room, height: size * 1.4),
            options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine], context: nil
        )
    }
}

private struct NuclideChart {
    let nuclides: [Nuclide]
    let open: (Nuclide) -> Void

    private static let zoomRange: ClosedRange<CGFloat> = 0.12...3
}

#if os(macOS)
extension NuclideChart: NSViewRepresentable {
    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSScrollView()
        let view = NuclideView(board: NuclideBoard(nuclides: nuclides))
        view.open = open
        scroll.documentView = view
        scroll.hasHorizontalScroller = true
        scroll.hasVerticalScroller = true
        scroll.drawsBackground = false
        scroll.allowsMagnification = true
        scroll.minMagnification = Self.zoomRange.lowerBound
        scroll.maxMagnification = Self.zoomRange.upperBound
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) { (scroll.documentView as? NuclideView)?.open = open }
}

private final class NuclideView: NSView {
    var open: (Nuclide) -> Void = { _ in }
    private let board: NuclideBoard

    init(board: NuclideBoard) {
        self.board = board
        super.init(frame: CGRect(origin: .zero, size: board.size))
        addGestureRecognizer(NSClickGestureRecognizer(target: self, action: #selector(clicked)))
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("Not made from a storyboard") }

    /// From the top, as on iOS.
    override var isFlipped: Bool { true }

    override func draw(_ area: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        board.draw(area, in: context, isDetailed: (enclosingScrollView?.magnification ?? 1) > 0.4)
    }

    @objc private func clicked(_ gesture: NSClickGestureRecognizer) {
        if let nuclide = board.nuclide(at: gesture.location(in: self)) { open(nuclide) }
    }
}
#else
extension NuclideChart: UIViewRepresentable {
    func makeUIView(context: Context) -> UIScrollView {
        let scroll = UIScrollView()
        let view = NuclideView(board: NuclideBoard(nuclides: nuclides))
        view.open = open
        scroll.addSubview(view)
        scroll.contentSize = view.bounds.size
        scroll.delegate = context.coordinator
        scroll.minimumZoomScale = Self.zoomRange.lowerBound
        scroll.maximumZoomScale = Self.zoomRange.upperBound
        scroll.alwaysBounceVertical = true
        context.coordinator.view = view
        return scroll
    }

    func updateUIView(_ scroll: UIScrollView, context: Context) { context.coordinator.view?.open = open }

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator: NSObject, UIScrollViewDelegate {
        fileprivate weak var view: NuclideView?

        func viewForZooming(in scrollView: UIScrollView) -> UIView? { view }
    }
}

private final class NuclideView: UIView {
    var open: (Nuclide) -> Void = { _ in }
    private let board: NuclideBoard

    init(board: NuclideBoard) {
        self.board = board
        super.init(frame: CGRect(origin: .zero, size: board.size))
        let tiles = NuclideLayer(board: board)
        tiles.frame = bounds
        layer.addSublayer(tiles)
        tiles.setNeedsDisplay()
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tapped)))
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("Not made from a storyboard") }

    @objc private func tapped(_ gesture: UITapGestureRecognizer) {
        if let nuclide = board.nuclide(at: gesture.location(in: self)) { open(nuclide) }
    }
}

/// Draws in tiles, on background threads, and sharp at every zoom.
private final class NuclideLayer: CATiledLayer {
    private let board: NuclideBoard?

    init(board: NuclideBoard) {
        self.board = board
        super.init()
        tileSize = CGSize(width: 768, height: 768)
        levelsOfDetail = 5
        levelsOfDetailBias = 3
    }

    override init(layer: Any) {
        board = (layer as? NuclideLayer)?.board
        super.init(layer: layer)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("Not made from a storyboard") }

    override class func fadeDuration() -> CFTimeInterval { 0.1 }

    override func draw(in context: CGContext) {
        UIGraphicsPushContext(context)
        defer { UIGraphicsPopContext() }
        board?.draw(context.boundingBoxOfClipPath, in: context, isDetailed: context.ctm.a > 0.9)
    }
}
#endif
