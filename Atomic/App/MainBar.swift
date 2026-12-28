import AtomicCore
import SwiftUI

extension View {
    /// What the main screens share on Android: the logo with the tier at one end of the top bar; search, the account
    /// and settings at the other; Ask Atomic floating at the bottom.
    /// - Parameter title: not shown, but it names the screen for VoiceOver and the back button's menu.
    func mainScreen(title: String) -> some View {
        navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { MainBar() }
            .withoutTitleOnPad()
    }

    /// On an iPad the tabs are where a title would be, and it would get a row of its own below them.
    @ViewBuilder fileprivate func withoutTitleOnPad() -> some View {
        #if os(iOS)
        if #available(iOS 18.0, *), isPad { toolbar(removing: .title) } else { self }
        #else
        self
        #endif
    }
}

@MainActor private var isPad: Bool {
    #if os(iOS)
    UIDevice.current.userInterfaceIdiom == .pad
    #else
    false
    #endif
}

struct MainBar: ToolbarContent {
    var body: some ToolbarContent {
        #if os(iOS)
        if #available(iOS 26.0, macOS 26.0, *) {
            // The logo is no button, so it gets no glass behind it.
            ToolbarItem(placement: .topBarLeading) { Brand() }.sharedBackgroundVisibility(.hidden)
        } else {
            ToolbarItem(placement: .topBarLeading) { Brand() }
        }
        // Takes the title's place, which would repeat the selected tab's name.
        if !isPad {
            ToolbarItem(placement: .principal) { Color.clear.frame(width: 1, height: 1).accessibilityHidden(true) }
        }
        #endif
        ToolbarItemGroup(placement: .topBarTrailing) {
            NavigationLink(value: Route.search) { Label(L("search"), image: "ic_search") }
            NavigationLink(value: Route.account) { Label(L("account"), image: "ic_account") }
            #if os(macOS)
            SettingsLink { Label(L("settings"), image: "ic_settings") }
            #else
            NavigationLink(value: Route.settings) { Label(L("settings"), image: "ic_settings") }
            #endif
        }
    }
}

struct Brand: View {
    @Environment(AppModel.self) private var model
    @Environment(Entitlements.self) private var entitlements

    private var tier: String {
        switch entitlements.tier {
        case .free: L("free")
        case .pro: L("get_pro_short")
        case .proPlus: L("pro_plus_badge")
        }
    }

    var body: some View {
        Button { model.showPro() } label: {
            HStack(spacing: 8) {
                Image("Logo").resizable().scaledToFit().frame(width: 32, height: 32)
                VStack(alignment: .leading, spacing: 1) {
                    Text(L("app_name")).font(.headline)
                    Text(tier)
                        .font(.caption2.bold())
                        .padding(.horizontal, 6)
                        .foregroundStyle(entitlements.hasPro ? Color(platform: .systemBackground) : .primary)
                        .background(entitlements.hasPro ? Color.accentColor : Color(platform: .systemGray4), in: .capsule)
                }
            }
            .fixedSize()
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("brand")
    }
}

struct AskAtomicButton: View {
    /// Only the picture, as over an element, a table or a tool.
    var isCompact = false
    /// On a Mac it has one place, at the end of the sidebar, and floats over nothing.
    var isInSidebar = false
    var place = ChatPlace()
    @Environment(ChatStore.self) private var chat

    var body: some View {
        #if os(macOS)
        if isInSidebar { button.frame(maxWidth: .infinity) }
        #else
        // Beside the chat there is nothing left to open.
        if !chat.isShown || chat.coversApp { button }
        #endif
    }

    private var button: some View {
        Button {
            if isInSidebar, chat.isShown { chat.isShown = false } else { chat.open(from: place) }
        } label: {
            if isCompact {
                Icon("ic_ai_mascot", size: 28)
            } else {
                Label { Text(L("ask_atomic")) } icon: { Icon("ic_ai_mascot") }
            }
        }
        .glassButton()
        .buttonBorderShape(isCompact ? .circle : .capsule)
        .controlSize(.large)
        .accessibilityLabel(L("ask_atomic"))
        .accessibilityIdentifier("ask-atomic")
    }
}

extension View {
    /// The chat's button on a table or a tool, whose own questions it then suggests.
    func askAtomic(from screen: String) -> some View {
        floatingButtons { AskAtomicButton(isCompact: true, place: ChatPlace(screen: screen)) }
    }
}
