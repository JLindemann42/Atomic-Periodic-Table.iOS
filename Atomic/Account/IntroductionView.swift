import SwiftUI

/// What the app can do, shown the first time it is opened. It looks like the device it starts on: a phone has a picture
/// that runs out of sight above the text, an iPad and a Mac show their own whole screen, and a Mac has its buttons in a
/// bar and answers to the Return and Escape keys. The asset catalogue has each picture once for every device, with the
/// same backgrounds as on Android.
struct IntroductionView: View {
    let finish: () -> Void
    @State private var page = 0
    @State private var width: CGFloat = 0
    /// What the status bar and the camera cover, where only the pictures go.
    @State private var covered = EdgeInsets()
    /// True on a phone on its side, where the picture goes beside the text.
    @State private var isWide = false

    private enum Device { case phone, pad, mac }

    private var device: Device {
        #if os(macOS)
        .mac
        #else
        UIDevice.current.userInterfaceIdiom == .pad ? .pad : .phone
        #endif
    }

    private struct Page {
        let picture: String
        let titleKey: String
        let textKey: String
    }

    private static let pages = [
        Page(picture: "intro-home", titleKey: "intro_welcome_title", textKey: "intro_welcome_description"),
        Page(picture: "intro-flashcards", titleKey: "intro_flashcards_title", textKey: "intro_flashcards_description"),
        Page(picture: "intro-calculator", titleKey: "intro_calculator_title", textKey: "intro_calculator_description"),
    ]

    /// The PRO page comes last.
    private static let last = pages.count

    var body: some View {
        pages
        .onGeometryChange(for: Bool.self) { $0.size.width > max($0.size.height, 700) } action: { isWide = $0 && device == .phone }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .onGeometryChange(for: EdgeInsets.self) { $0.safeAreaInsets } action: { covered = $0 }
        .background { Color(platform: .systemGroupedBackground).ignoresSafeArea() }
        .safeAreaInset(edge: .bottom, spacing: 0) { buttons }
    }

    @ViewBuilder private var pages: some View {
        #if os(macOS)
        Group {
            if page < Self.last { view(of: Self.pages[page]) } else { pro }
        }
        .id(page)
        .transition(.opacity)
        #else
        TabView(selection: $page) {
            ForEach(Self.pages.indices, id: \.self) { view(of: Self.pages[$0]).tag($0) }
            // Below the status bar, whether or not the system has already moved the page there.
            GeometryReader { space in
                pro
                    .padding(.top, max(0, covered.top - space.safeAreaInsets.top))
                    .padding(.leading, max(0, covered.leading - space.safeAreaInsets.leading))
                    .padding(.trailing, max(0, covered.trailing - space.safeAreaInsets.trailing))
            }
            .tag(Self.last)
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .ignoresSafeArea(.container, edges: [.top, .horizontal])
        #endif
    }

    /// Its text as wide as on the app's own page.
    private var pro: some View { ProView().textPage().readingPageWidth() }

    /// It has its background in it and fills the space it gets. What does not fit goes out at the sides, or on a phone at
    /// the bottom.
    private func picture(of page: Page) -> some View {
        Color.clear
            .overlay(alignment: device == .phone ? .top : .center) { Image(page.picture).resizable().scaledToFill() }
            .clipped()
            .accessibilityHidden(true)
            .ignoresSafeArea(.container, edges: [.top, .leading])
    }

    @ViewBuilder private func view(of page: Page) -> some View {
        if device == .phone { phonePage(page) } else { widePage(page) }
    }

    /// The whole screen of an iPad or a window of a Mac, with the text in the middle below it.
    private func widePage(_ page: Page) -> some View {
        VStack(spacing: 0) {
            // On an upright iPad a higher picture would have the sides of the iPad in it cut off.
            picture(of: page).frame(maxHeight: width > 0 ? width / 1.32 : nil).layoutPriority(1)
            VStack(spacing: 10) {
                HStack(spacing: 12) {
                    Image("Logo").resizable().scaledToFit().frame(width: 40, height: 40).accessibilityHidden(true)
                    Text(L(page.titleKey)).font(.title.bold()).minimumScaleFactor(0.7).accessibilityAddTraits(.isHeader)
                }
                Text(L(page.textKey)).foregroundStyle(.secondary).multilineTextAlignment(.center).frame(maxWidth: 560)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 24)
            .padding(.vertical, device == .pad ? 28 : 20)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func phonePage(_ page: Page) -> some View {
        let layout = isWide ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))
        return layout {
            picture(of: page)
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
            .padding(.trailing, isWide ? covered.trailing : 0)
        }
    }

    @ViewBuilder private var buttons: some View {
        if device == .mac {
            // One bar, as Mac windows that set something up have.
            VStack(spacing: 0) {
                Divider()
                ZStack {
                    dots
                    HStack(spacing: 12) {
                        if page > 0 { Button(L("back")) { withAnimation { page -= 1 } }.glassButton() }
                        Spacer()
                        if page < Self.last { skip.glassButton() }
                        next
                    }
                }
                .controlSize(.large)
                .padding(.horizontal, 20)
                .padding(.vertical, 14)
            }
            .background(Color(platform: .systemGroupedBackground))
        } else {
            VStack(spacing: 14) {
                dots
                HStack(spacing: 12) {
                    if page > 0 {
                        Button { withAnimation { page -= 1 } } label: { Icon("ic_arrow_back_whit") }
                            .glassButton()
                            .buttonBorderShape(.circle)
                            .accessibilityLabel(L("back"))
                    }
                    Spacer()
                    if page < Self.last { skip.padding(.horizontal, 12) }
                    next
                }
                .controlSize(.large)
            }
            // On an iPad they stay below the text instead of going to the screen's corners.
            .frame(maxWidth: device == .pad ? 560 : .infinity)
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity)
            .background(Color(platform: .systemGroupedBackground))
        }
    }

    private var dots: some View {
        HStack(spacing: 8) {
            ForEach(0...Self.last, id: \.self) { index in
                Capsule()
                    .fill(index == page ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.quaternary))
                    .frame(width: index == page ? 22 : 8, height: 8)
            }
        }
        .accessibilityHidden(true)
    }

    private var skip: some View { Button(L("intro_skip"), action: finish).keyboardShortcut(.cancelAction) }

    private var next: some View {
        Button(L(page < Self.last ? "intro_next" : "intro_finish")) {
            if page < Self.last { withAnimation { page += 1 } } else { finish() }
        }
        .keyboardShortcut(.defaultAction)
        .glassButton(isProminent: true)
        .buttonBorderShape(.capsule)
    }
}
