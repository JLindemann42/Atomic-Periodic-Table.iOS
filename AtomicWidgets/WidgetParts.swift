import SwiftUI
import WidgetKit

/// One of Atomic's own drawings, in a size that does not follow the text's, because a widget cannot grow.
func drawing(_ name: String, size: CGFloat) -> some View {
    Image(name).resizable().scaledToFit().frame(width: size, height: size).widgetAccentable().accessibilityHidden(true)
}

private struct Surface<Form: Shape>: ViewModifier {
    let colour: Color
    let shape: Form
    @Environment(\.widgetRenderingMode) private var mode

    func body(content: Content) -> some View {
        content.background(mode == .fullColor ? colour : Color.primary.opacity(0.15), in: shape)
    }
}

extension View {
    /// A surface within a widget. On a tinted Home Screen and a Mac's desktop a widget has one colour, in which text on a
    /// solid surface would not be seen.
    func surface(_ colour: Color, in shape: some Shape) -> some View { modifier(Surface(colour: colour, shape: shape)) }
}

/// The look that the Learn and Flashcards widgets share.
enum PlayStyle {
    static let background = Color.adaptive(light: 0xDAE4FF, dark: 0x1B2A49)
    static let button = Color.adaptive(light: 0xFFFFFF, dark: 0x0F1A30)
    static let padding: CGFloat = 14
}

/// A filled button, or what looks like one within a link.
struct WidgetPill: View {
    let text: String
    var icon: String?
    @Environment(\.widgetRenderingMode) private var mode

    var body: some View {
        HStack(spacing: 5) {
            if let icon { drawing(icon, size: 18) }
            Text(text).font(.footnote.bold()).lineLimit(1).minimumScaleFactor(0.7)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .foregroundStyle(mode == .fullColor ? Color.onAccent : .primary)
        .surface(.accentColor, in: .capsule)
    }
}
