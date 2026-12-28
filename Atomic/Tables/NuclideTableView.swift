import AtomicCore
import SwiftUI
import UIKit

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
        .background(Color(.systemGroupedBackground))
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
        }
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

/// Three thousand squares, far too many for a view each. UIKit's tiled layer draws only what is on screen, sharp at
/// every zoom.
private struct NuclideChart: UIViewRepresentable {
    let nuclides: [Nuclide]
    let open: (Nuclide) -> Void

    func makeUIView(context: Context) -> UIScrollView {
        let scroll = UIScrollView()
        let board = NuclideBoard(nuclides: nuclides)
        board.open = open
        scroll.addSubview(board)
        scroll.contentSize = board.bounds.size
        scroll.delegate = context.coordinator
        scroll.minimumZoomScale = 0.12
        scroll.maximumZoomScale = 3
        scroll.alwaysBounceVertical = true
        context.coordinator.board = board
        return scroll
    }

    func updateUIView(_ scroll: UIScrollView, context: Context) { context.coordinator.board?.open = open }

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator: NSObject, UIScrollViewDelegate {
        weak var board: NuclideBoard?

        func viewForZooming(in scrollView: UIScrollView) -> UIView? { board }
    }
}

private final class NuclideBoard: UIView {
    /// A square large enough to tap.
    static let side: CGFloat = 44

    var open: (Nuclide) -> Void = { _ in }
    private let places: [Place: Nuclide]

    struct Place: Hashable {
        let column: Int
        let row: Int
    }

    init(nuclides: [Nuclide]) {
        places = Dictionary(
            nuclides.map { (Place(column: $0.protons, row: $0.neutrons), $0) }, uniquingKeysWith: { first, _ in first }
        )
        let columns = (nuclides.map(\.protons).max() ?? 0) + 2
        let rows = (nuclides.map(\.neutrons).max() ?? 0) + 2
        let frame = CGRect(x: 0, y: 0, width: CGFloat(columns) * Self.side, height: CGFloat(rows) * Self.side)
        super.init(frame: frame)
        let tiles = NuclideLayer(places: places)
        tiles.frame = frame
        layer.addSublayer(tiles)
        tiles.setNeedsDisplay()
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tapped)))
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("Not made from a storyboard") }

    @objc private func tapped(_ gesture: UITapGestureRecognizer) {
        let point = gesture.location(in: self)
        let place = Place(column: Int(point.x / Self.side), row: Int(point.y / Self.side))
        if let nuclide = places[place] { open(nuclide) }
    }
}

/// Drawn on background threads, so it only reads what it was made with.
private final class NuclideLayer: CATiledLayer {
    private let places: [NuclideBoard.Place: Nuclide]

    init(places: [NuclideBoard.Place: Nuclide]) {
        self.places = places
        super.init()
        tileSize = CGSize(width: 768, height: 768)
        levelsOfDetail = 5
        levelsOfDetailBias = 3
    }

    override init(layer: Any) {
        places = (layer as? NuclideLayer)?.places ?? [:]
        super.init(layer: layer)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("Not made from a storyboard") }

    override class func fadeDuration() -> CFTimeInterval { 0.1 }

    override func draw(in context: CGContext) {
        let side: CGFloat = 44
        let area = context.boundingBoxOfClipPath
        // Below this a square is a few points wide, and its text a blur.
        let isDetailed = context.ctm.a > 0.9
        UIGraphicsPushContext(context)
        defer { UIGraphicsPopContext() }
        for row in Int(max(area.minY, 0) / side)...Int(max(area.maxY, 0) / side) {
            for column in Int(max(area.minX, 0) / side)...Int(max(area.maxX, 0) / side) {
                guard let nuclide = places[NuclideBoard.Place(column: column, row: row)] else { continue }
                let square = CGRect(x: CGFloat(column) * side, y: CGFloat(row) * side, width: side, height: side)
                UIColor(rgb: nuclide.decay.colour).setFill()
                UIBezierPath(roundedRect: square.insetBy(dx: 1, dy: 1), cornerRadius: 6).fill()
                guard isDetailed else { continue }
                let colour = nuclide.decay.isDark ? UIColor.white : UIColor.black
                write("\(nuclide.massNumber)", size: 9, colour: colour.withAlphaComponent(0.8), at: square.minY + 4, in: square)
                write(nuclide.symbol, size: 15, weight: .semibold, colour: colour, at: square.minY + 12, in: square)
                write(nuclide.decayText, size: 8, colour: colour.withAlphaComponent(0.8), at: square.maxY - 13, in: square)
            }
        }
    }

    private func write(
        _ text: String, size: CGFloat, weight: UIFont.Weight = .medium, colour: UIColor, at top: CGFloat, in square: CGRect
    ) {
        let string = NSAttributedString(
            string: text, attributes: [.font: UIFont.systemFont(ofSize: size, weight: weight), .foregroundColor: colour]
        )
        let width = string.size().width
        let room = square.width - 4
        string.draw(
            with: CGRect(x: square.midX - min(width, room) / 2, y: top, width: room, height: size * 1.4),
            options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine], context: nil
        )
    }
}
