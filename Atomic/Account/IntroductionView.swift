import SwiftUI

/// What the app can do, shown the first time it is opened.
struct IntroductionView: View {
    let finish: () -> Void
    @State private var page = 0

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
        TabView(selection: $page) {
            ForEach(Self.pages.indices, id: \.self) { view(of: Self.pages[$0]).tag($0) }
            ProView().tag(Self.last)
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .background(Color(uiColor: .systemGroupedBackground))
        .safeAreaInset(edge: .bottom, spacing: 0) { buttons }
    }

    private func view(of page: Page) -> some View {
        VStack(spacing: 0) {
            LinearGradient(colors: page.sky.map { Color(rgb: $0) }, startPoint: .top, endPoint: .bottom)
                .overlay(alignment: .top) {
                    // The screen runs out of the picture at the bottom.
                    Image(page.picture)
                        .resizable()
                        .scaledToFit()
                        .clipShape(.rect(cornerRadius: 36))
                        .shadow(color: .black.opacity(0.25), radius: 20, y: 8)
                        .frame(maxWidth: 270)
                        .padding(.top, 84)
                        .accessibilityHidden(true)
                }
                .clipped()
                .ignoresSafeArea(edges: .top)
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    Image("Logo").resizable().scaledToFit().frame(width: 40, height: 40).accessibilityHidden(true)
                    Text(L(page.titleKey)).font(.title.bold()).minimumScaleFactor(0.7).accessibilityAddTraits(.isHeader)
                }
                Text(L(page.textKey)).foregroundStyle(.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(24)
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
        .background(Color(uiColor: .systemGroupedBackground))
    }
}
