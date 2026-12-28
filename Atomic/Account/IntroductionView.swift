import SwiftUI

/// What the app can do, shown the first time it is opened.
struct IntroductionView: View {
    let finish: () -> Void
    @State private var page = 0
    /// True when the picture goes beside the text.
    @State private var isWide = false

    private struct Page {
        let picture: String
        let titleKey: String
        let textKey: String
        /// The sky behind the picture.
        let sky: [UInt32]
    }

    private static let pages = [
        Page(
            picture: "intro-home", titleKey: "intro_welcome_title", textKey: "intro_welcome_description",
            sky: [0x6F8FA0, 0xA9C2CB]
        ),
        Page(
            picture: "intro-flashcards", titleKey: "intro_flashcards_title", textKey: "intro_flashcards_description",
            sky: [0xC98B78, 0xF0B05F]
        ),
        Page(
            picture: "intro-calculator", titleKey: "intro_calculator_title", textKey: "intro_calculator_description",
            sky: [0xA8998A, 0xD9C8B4]
        ),
    ]

    /// The PRO page comes last.
    private static let last = pages.count

    var body: some View {
        pages
        .onGeometryChange(for: Bool.self) { $0.size.width > max($0.size.height, 700) } action: { isWide = $0 }
        // The pages end below the status bar, and the first ones' sky goes on behind it.
        .background {
            HStack(spacing: 0) {
                sky
                if isWide { Color(platform: .systemGroupedBackground) }
            }
            .ignoresSafeArea()
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { buttons }
    }

    @ViewBuilder private var pages: some View {
        #if os(macOS)
        Group {
            if page < Self.last { view(of: Self.pages[page]) } else { ProView() }
        }
        .id(page)
        .transition(.opacity)
        #else
        TabView(selection: $page) {
            ForEach(Self.pages.indices, id: \.self) { view(of: Self.pages[$0]).tag($0) }
            ProView().tag(Self.last)
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        #endif
    }

    private var sky: Color {
        page < Self.last ? Color(rgb: Self.pages[page].sky[0]) : Color(platform: .systemGroupedBackground)
    }

    private func view(of page: Page) -> some View {
        let layout = isWide ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))
        return layout {
            LinearGradient(colors: page.sky.map { Color(rgb: $0) }, startPoint: .top, endPoint: .bottom)
                .overlay(alignment: .top) {
                    // The screen runs out of the picture at the bottom.
                    Image(page.picture)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 290)
                        .fixedSize(horizontal: false, vertical: true)
                        .clipShape(.rect(cornerRadius: 40))
                        .shadow(color: .black.opacity(0.25), radius: 20, y: 8)
                        .padding(.top, 36)
                        .accessibilityHidden(true)
                }
                .clipped()
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    Image("Logo").resizable().scaledToFit().frame(width: 40, height: 40).accessibilityHidden(true)
                    Text(L(page.titleKey)).font(.title.bold()).minimumScaleFactor(0.7).accessibilityAddTraits(.isHeader)
                }
                Text(L(page.textKey)).foregroundStyle(.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, maxHeight: isWide ? .infinity : nil, alignment: .leading)
            .padding(isWide ? 48 : 24)
            .background(Color(platform: .systemGroupedBackground))
        }
    }

    private var buttons: some View {
        VStack(spacing: 14) {
            HStack(spacing: 8) {
                ForEach(0...Self.last, id: \.self) { index in
                    Capsule()
                        .fill(index == page ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.quaternary))
                        .frame(width: index == page ? 22 : 8, height: 8)
                }
            }
            .accessibilityHidden(true)
            HStack(spacing: 12) {
                if page > 0 {
                    Button { withAnimation { page -= 1 } } label: { Icon("ic_arrow_back_whit") }
                        .glassButton()
                        .buttonBorderShape(.circle)
                        .accessibilityLabel(L("back"))
                }
                Spacer()
                if page < Self.last { Button(L("intro_skip"), action: finish).padding(.horizontal, 12) }
                Button(L(page < Self.last ? "intro_next" : "intro_finish")) {
                    if page < Self.last { withAnimation { page += 1 } } else { finish() }
                }
                .glassButton(isProminent: true)
                .buttonBorderShape(.capsule)
            }
            .controlSize(.large)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .background(Color(platform: .systemGroupedBackground))
    }
}
