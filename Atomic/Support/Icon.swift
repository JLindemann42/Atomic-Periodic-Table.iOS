import SwiftUI

/// One of Atomic's own drawings, the same ones as on Android, Windows and the web. `tools/port/icons.mjs` takes them
/// from Android by the names written in this app. Bars size a plain `Image` themselves; this one grows with the text.
struct Icon: View {
    let name: String
    @ScaledMetric private var size: CGFloat

    init(_ name: String, size: CGFloat = 24, relativeTo style: Font.TextStyle = .body) {
        self.name = name
        _size = ScaledMetric(wrappedValue: size, relativeTo: style)
    }

    var body: some View {
        Image(name).resizable().scaledToFit().frame(width: size, height: size).accessibilityHidden(true)
    }
}
