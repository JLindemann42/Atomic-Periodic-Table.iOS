import SwiftUI

// Liquid Glass came with iOS 26. Bars, menus and sheets get it by themselves; this file is for what floats over a
// screen, with the closest older look on iOS 17 and 18.

extension View {
    @ViewBuilder func glassButton(isProminent: Bool = false) -> some View {
        if #available(iOS 26.0, *) {
            if isProminent { buttonStyle(.glassProminent) } else { buttonStyle(.glass) }
        } else if isProminent {
            buttonStyle(.borderedProminent)
        } else {
            buttonStyle(.bordered).background(.thinMaterial, in: .capsule)
        }
    }

    /// Glass behind a capsule that holds several controls.
    @ViewBuilder func glassSurface() -> some View {
        if #available(iOS 26.0, *) {
            glassEffect(.regular, in: .capsule)
        } else {
            background(.regularMaterial, in: .capsule)
        }
    }

    /// A strip along the leading side, which the content scrolls beneath.
    @ViewBuilder func leadingBar<Bar: View>(@ViewBuilder _ bar: () -> Bar) -> some View {
        if #available(iOS 26.0, *) {
            safeAreaBar(edge: .leading, spacing: 0, content: bar)
        } else {
            safeAreaInset(edge: .leading, spacing: 0) { bar().background(.bar) }
        }
    }

    /// Blurs what is beneath the bars evenly, for bars whose text has nothing behind it.
    @ViewBuilder func evenBlurUnderBars() -> some View {
        if #available(iOS 26.0, *) { scrollEdgeEffectStyle(.hard, for: [.top, .leading]) } else { self }
    }

    /// A bar under the navigation bar, which the content scrolls beneath.
    @ViewBuilder func topBar<Bar: View>(@ViewBuilder _ bar: () -> Bar) -> some View {
        if #available(iOS 26.0, *) {
            safeAreaBar(edge: .top, spacing: 0, content: bar)
        } else {
            safeAreaInset(edge: .top, spacing: 0) { bar().background(.bar) }
        }
    }

    /// Buttons over the screen's lower trailing corner. What scrolls can be scrolled clear of them.
    func floatingButtons<Buttons: View>(
        clearance: CGFloat = 72, @ViewBuilder _ buttons: @escaping () -> Buttons
    ) -> some View {
        contentMargins(.bottom, clearance, for: .scrollContent)
            .overlay(alignment: .bottomTrailing) {
                GlassGroup { VStack(alignment: .trailing, spacing: 12, content: buttons) }.padding(16)
            }
    }

    /// The content of a panel that slides up from the bottom, as Android's do.
    func panel(title: String) -> some View {
        NavigationStack {
            scrollContentBackground(.hidden)
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

/// Glass cannot sample other glass, so shapes that are close together share a container.
struct GlassGroup<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: 8, content: content)
        } else {
            content()
        }
    }
}
