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

    private static func tile(_ traits: UITraitCollection) -> UIColor {
        UIColor(rgb: traits.userInterfaceStyle == .dark ? 0x404659 : 0xD9E2FF)
    }

    /// An element's tile when it shows no group or scale.
    static let elementTile = Color(uiColor: UIColor { tile($0) })

    /// A group's colour on a tile, mixed with the tile's own so that the text stays readable. Android's shares.
    static func tile(_ category: ElementCategory) -> Color {
        Color(uiColor: UIColor { traits in
            tile(traits).mixed(with: UIColor(rgb: category.colour), share: traits.userInterfaceStyle == .dark ? 0.45 : 0.55)
        })
    }
}
