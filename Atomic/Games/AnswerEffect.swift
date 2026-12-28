import SwiftUI

/// Discs that drift and rings that grow over the whole game once a question is answered: green when it was right, red
/// when not. The numbers are those of Android's `AnimatedEffectView`.
struct AnswerEffect: View {
    static let duration = 2.0
    private static let fade = 0.3

    /// Places and distances are shares of the screen; radii are points on a phone.
    private struct Disc {
        let x = Double.random(in: -0.1...1)
        let y = Double.random(in: -0.1...1)
        let angle = Double.random(in: 0..<2 * .pi)
        let speed = Double.random(in: 0.2...1.3)
        let radius = Double.random(in: 11...36)
        let growth = Double.random(in: 4...36)
    }

    /// A ring near one of the edges. Its sizes are shares of the screen's shorter side.
    private struct Ring {
        let edge = Int.random(in: 0..<4)
        let along = Double.random(in: 0...1)
        let inset = Double.random(in: 0...1)
        let radius = Double.random(in: 0.15...0.5)
        let start = Double.random(in: 0.8...1)
    }

    let isCorrect: Bool
    @State private var began = Date.now
    @State private var discs = (0..<12).map { _ in Disc() }
    @State private var rings = (0..<4).map { _ in Ring() }

    private var palette: [Color] {
        (isCorrect ? [0x43A047, 0x388E3C, 0x81C784] : [0xD32F2F, 0xC62828, 0xFFCDD2]).map { Color(rgb: $0) }
    }

    var body: some View {
        TimelineView(.animation) { time in
            let elapsed = time.date.timeIntervalSince(began)
            Canvas { context, size in draw(in: &context, size, elapsed) }
                .opacity(max(0, min(1, elapsed / Self.fade, (Self.duration - elapsed) / Self.fade)))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func draw(in context: inout GraphicsContext, _ size: CGSize, _ elapsed: Double) {
        let linear = min(max((elapsed - Self.fade) / (Self.duration - 2 * Self.fade), 0), 1)
        // Slow at both ends, as Android's animations are unless told otherwise.
        let part = (1 - cos(linear * .pi)) / 2
        let short = min(size.width, size.height)
        let scale = max(1, short / 400)
        for (index, disc) in discs.enumerated() {
            let centre = CGPoint(
                x: size.width * (disc.x + cos(disc.angle) * disc.speed / 8 * part),
                y: size.height * (disc.y + sin(disc.angle) * disc.speed / 8 * part)
            )
            context.fill(circle(centre, (disc.radius + disc.growth * part) * scale), with: .color(palette[index % 3]))
        }
        for (index, ring) in rings.enumerated() {
            let radius = ring.radius * short
            let inset = radius / 2 + ring.inset * (0.06 * short + radius / 2)
            let centre = switch ring.edge {
            case 0: CGPoint(x: ring.along * size.width, y: inset)
            case 1: CGPoint(x: ring.along * size.width, y: size.height - inset)
            case 2: CGPoint(x: inset, y: ring.along * size.height)
            default: CGPoint(x: size.width - inset, y: ring.along * size.height)
            }
            context.stroke(
                circle(centre, radius * (ring.start + (1 - ring.start) * part)), with: .color(palette[(index + 1) % 3]),
                lineWidth: 0.08 * short
            )
        }
    }

    private func circle(_ centre: CGPoint, _ radius: Double) -> Path {
        Path(ellipseIn: CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2))
    }
}
