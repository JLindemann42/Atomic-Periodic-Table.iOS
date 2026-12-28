import SwiftUI

// Liquid Glass came with iOS 26. Bars, menus and sheets get it by themselves; this file is for what floats over a
// screen, with the closest older look on iOS 17 and 18.

extension View {
    @ViewBuilder func glassButton(isProminent: Bool = false) -> some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            if isProminent { buttonStyle(.glassProminent) } else { buttonStyle(.glass) }
        } else if isProminent {
            buttonStyle(.borderedProminent)
        } else {
            buttonStyle(.bordered).background(.thinMaterial, in: .capsule)
        }
    }

    /// Glass behind a capsule that holds several controls.
    @ViewBuilder func glassSurface() -> some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            glassEffect(.regular, in: .capsule)
        } else {
            background(.regularMaterial, in: .capsule)
        }
    }

    /// The same behind a box, for controls in more than one row.
    @ViewBuilder func glassSurface(cornerRadius: CGFloat) -> some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
        } else {
            background(.regularMaterial, in: .rect(cornerRadius: cornerRadius))
        }
    }

    /// Takes away the system's own blur along these edges, for a screen that brings its own.
    @ViewBuilder func withoutEdgeEffect(_ edges: Edge.Set) -> some View {
        if #available(iOS 26.0, macOS 26.0, *) { scrollEdgeEffectHidden(true, for: edges) } else { self }
    }

    /// A bar at the bottom, which the content scrolls beneath.
    @ViewBuilder func bottomBar<Bar: View>(@ViewBuilder _ bar: () -> Bar) -> some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            safeAreaBar(edge: .bottom, spacing: 0, content: bar)
        } else {
            safeAreaInset(edge: .bottom, spacing: 0) { bar().background(.bar) }
        }
    }

    /// A bar under the navigation bar, which the content scrolls beneath.
    @ViewBuilder func topBar<Bar: View>(@ViewBuilder _ bar: () -> Bar) -> some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            safeAreaBar(edge: .top, spacing: 0, content: bar)
        } else {
            safeAreaInset(edge: .top, spacing: 0) { bar().background(.bar) }
        }
    }

    /// Buttons over the screen's lower trailing corner. What scrolls can be scrolled clear of them.
    /// - Parameter isInRow: true where the content is all on screen, so that they have to keep below it.
    func floatingButtons<Buttons: View>(
        clearance: CGFloat = 72, isInRow: Bool = false, @ViewBuilder _ buttons: @escaping () -> Buttons
    ) -> some View {
        let layout = isInRow
            ? AnyLayout(HStackLayout(spacing: 12)) : AnyLayout(VStackLayout(alignment: .trailing, spacing: 12))
        return contentMargins(.bottom, clearance, for: .scrollContent)
            .overlay(alignment: .bottomTrailing) {
                GlassGroup { layout { buttons() } }
                    .padding(.horizontal, isInRow ? 24 : 16)
                    .padding(.bottom, isInRow ? 8 : 16)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    .ignoresSafeArea(.container, edges: isInRow ? .bottom : [])
            }
    }

    /// The content of a panel that slides up from the bottom, as Android's do. An iPad shows it in the middle of the
    /// screen, and a Mac as a sheet with a button that closes it.
    func panel(title: String) -> some View { modifier(Panel(title: title)) }
}

private struct Panel: ViewModifier {
    let title: String
    @Environment(\.dismiss) private var dismiss

    func body(content: Content) -> some View {
        #if os(macOS)
        SheetPage {
        } title: {
            Text(title).font(.headline)
        } trailing: {
            Button(L("ok")) { dismiss() }.keyboardShortcut(.cancelAction)
        } content: {
            content.scrollContentBackground(.hidden).buttonStyle(.plain)
        }
        .frame(width: 480, height: 560)
        #else
        NavigationStack {
            content
                .scrollContentBackground(.hidden)
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        #endif
    }
}

/// Glass cannot sample other glass, so shapes that are close together share a container.
struct GlassGroup<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            GlassEffectContainer(spacing: 8, content: content)
        } else {
            content()
        }
    }
}
