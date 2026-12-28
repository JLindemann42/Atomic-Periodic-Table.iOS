import AtomicCore
import SwiftUI
import UIKit

extension UIColor {
    convenience init(rgb: UInt32) {
        self.init(
            red: CGFloat(rgb >> 16 & 0xFF) / 255, green: CGFloat(rgb >> 8 & 0xFF) / 255, blue: CGFloat(rgb & 0xFF) / 255,
            alpha: 1
        )
    }

    /// This colour with `share` of `other` mixed in.
    func mixed(with other: UIColor, share: CGFloat) -> UIColor {
        var a = (r: CGFloat(0), g: CGFloat(0), b: CGFloat(0), alpha: CGFloat(0))
        var b = a
        getRed(&a.r, green: &a.g, blue: &a.b, alpha: &a.alpha)
        other.getRed(&b.r, green: &b.g, blue: &b.b, alpha: &b.alpha)
        func mix(_ x: CGFloat, _ y: CGFloat) -> CGFloat { x + (y - x) * share }
        return UIColor(red: mix(a.r, b.r), green: mix(a.g, b.g), blue: mix(a.b, b.b), alpha: 1)
    }
}

extension Color {
    init(rgb: UInt32) { self.init(uiColor: UIColor(rgb: rgb)) }

    /// Text on the accent colour, which is dark in light mode and light in the dark.
    static let onAccent = Color(uiColor: .systemBackground)

    /// An element's tile when it shows no group or scale: the colour of iOS's own cards.
    static let elementTile = Color(uiColor: .secondarySystemGroupedBackground)

    /// A group's colour on a tile, mixed with a plain tile's so that the text stays readable. Android's shares.
    static func tile(_ category: ElementCategory) -> Color {
        Color(uiColor: UIColor { traits in
            UIColor.secondarySystemGroupedBackground.resolvedColor(with: traits).mixed(
                with: UIColor(rgb: category.colour), share: traits.userInterfaceStyle == .dark ? 0.45 : 0.55
            )
        })
    }
}

extension View {
    /// The surface of an element's tile, large in the table and small in a list.
    func tileSurface(_ colour: Color, cornerRadius: CGFloat) -> some View {
        background(colour, in: .rect(cornerRadius: cornerRadius))
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius).strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5)
            }
    }
}
