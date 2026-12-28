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
    }
}

private struct MainBar: ToolbarContent {
    var body: some ToolbarContent {
        if #available(iOS 26.0, *) {
            // The logo is no button, so it gets no glass behind it.
            ToolbarItem(placement: .topBarLeading) { Brand() }.sharedBackgroundVisibility(.hidden)
        } else {
            ToolbarItem(placement: .topBarLeading) { Brand() }
        }
        // Takes the title's place, which would repeat the selected tab's name.
        ToolbarItem(placement: .principal) { Color.clear.frame(width: 1, height: 1).accessibilityHidden(true) }
        ToolbarItemGroup(placement: .topBarTrailing) {
            NavigationLink(value: Route.search) { Label(L("search"), systemImage: "magnifyingglass") }
            NavigationLink(value: Route.account) { Label(L("account"), systemImage: "person.crop.circle") }
            NavigationLink(value: Route.settings) { Label(L("settings"), systemImage: "gearshape") }
        }
    }
}

private struct Brand: View {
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
        Button { model.tab = .pro } label: {
            HStack(spacing: 8) {
                Image("Logo").resizable().scaledToFit().frame(width: 32, height: 32)
                VStack(alignment: .leading, spacing: 1) {
                    Text(L("app_name")).font(.headline)
                    Text(tier)
                        .font(.caption2.bold())
                        .padding(.horizontal, 6)
                        .foregroundStyle(entitlements.hasPro ? Color(.systemBackground) : .primary)
                        .background(entitlements.hasPro ? Color.accentColor : Color(.systemGray4), in: .capsule)
                }
            }
            .fixedSize()
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("brand")
    }
}

struct AskAtomicButton: View {
    /// Only the picture, as on the element page.
    var isCompact = false
    @State private var isShown = false

    var body: some View {
        Button { isShown = true } label: {
            if isCompact {
                Image(systemName: "sparkles").frame(width: 28, height: 28)
            } else {
                Label(L("ask_atomic"), systemImage: "sparkles")
            }
        }
        .glassButton()
        .buttonBorderShape(isCompact ? .circle : .capsule)
        .controlSize(.large)
        .accessibilityLabel(L("ask_atomic"))
        .sheet(isPresented: $isShown) {
            NotPortedView(title: L("ask_atomic"), icon: "sparkles")
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
        }
    }
}
