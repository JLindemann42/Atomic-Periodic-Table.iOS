import SwiftUI

/// The electrons on their shells, innermost first, around the symbol.
struct ShellDiagram: View {
    let symbol: String
    let shells: [Int]

    var body: some View {
        Canvas { context, size in
            let centre = CGPoint(x: size.width / 2, y: size.height / 2)
            let dot: CGFloat = 3
            let outer = min(size.width, size.height) / 2 - dot - 1
            let inner = outer * 0.25
            for (index, electrons) in shells.enumerated() {
                let radius = inner + (outer - inner) * CGFloat(index + 1) / CGFloat(shells.count)
                let ring = CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2)
                context.stroke(Path(ellipseIn: ring), with: .color(.secondary.opacity(0.5)), lineWidth: 1)
                for electron in 0..<electrons {
                    // From the top, clockwise.
                    let angle = 2 * CGFloat.pi * CGFloat(electron) / CGFloat(electrons) - CGFloat.pi / 2
                    let spot = CGPoint(x: centre.x + radius * cos(angle), y: centre.y + radius * sin(angle))
                    let circle = CGRect(x: spot.x - dot, y: spot.y - dot, width: dot * 2, height: dot * 2)
                    context.fill(Path(ellipseIn: circle), with: .color(.accentColor))
                }
            }
            context.draw(Text(symbol).font(.headline), at: centre)
        }
        .accessibilityElement()
        .accessibilityLabel(shells.map(String.init).joined(separator: ", "))
    }
}
