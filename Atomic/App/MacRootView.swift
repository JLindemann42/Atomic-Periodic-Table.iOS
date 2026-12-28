#if os(macOS)
import AtomicCore
import SwiftUI

/// What the sidebar can show. A Mac has room for every table and tool there, where a phone has a tab with a list.
enum MacPlace: Hashable {
    case home, learn, pro
    case table(ReferenceTable)
    case tool(Tool)
}

/// The Mac's window: the sidebar, and beside it a stack of screens for what is chosen there.
struct MacRootView: View {
    @Environment(AppModel.self) private var model
    @AppStorage(SettingsKey.introductionShown) private var isIntroduced = false

    var body: some View {
        NavigationSplitView {
            MacSidebar().navigationSplitViewColumnWidth(min: 210, ideal: 240, max: 320)
        } detail: {
            TabStack(isInFront: true) { screen.toolbar { MainBar() } }.id(model.place)
        }
        .askAtomicPanel()
        .fullScreenCover(isPresented: Binding { !isIntroduced } set: { isIntroduced = !$0 }) {
            IntroductionView { isIntroduced = true }
        }
    }

    @ViewBuilder private var screen: some View {
        switch model.place {
        case .home: WithElements { PeriodicTableView(table: $0) }.navigationTitle(L("ios_home"))
        case .learn: LearnView().navigationTitle(L("learn_title"))
        case .pro: ProView().textPage().navigationTitle(L("pro_title"))
        case .table(let table): table.screen
        case .tool(let tool): tool.screen
        }
    }
}

private struct MacSidebar: View {
    @Environment(AppModel.self) private var model
    @Environment(Entitlements.self) private var entitlements

    var body: some View {
        VStack(spacing: 0) {
            list
            Divider()
            AskAtomicButton(isInSidebar: true).padding(12)
        }
    }

    private var list: some View {
        List(selection: Binding<MacPlace?> { model.place } set: { if let place = $0 { model.place = place } }) {
            Brand().padding(.bottom, 6).selectionDisabled()
            MacSidebarRow(title: L("ios_home"), icon: "ic_grid").tag(MacPlace.home).accessibilityIdentifier("home")
            MacSidebarRow(title: L("learn_title"), icon: "ic_learn").tag(MacPlace.learn).accessibilityIdentifier("learn")
            MacSidebarRow(title: entitlements.hasPro ? L("get_pro_short") : L("get_pro"), icon: "ic_star")
                .tag(MacPlace.pro)
                .accessibilityIdentifier("pro")
            MacSidebarSection<ReferenceTable>(title: L("Tables")) { .table($0) }
            MacSidebarSection<Tool>(title: L("tools")) { .tool($0) }
        }
    }
}

/// The tables or the tools, in the user's own order, which dragging a row changes.
private struct MacSidebarSection<Item: DirectoryItem>: View {
    let title: String
    let place: (Item) -> MacPlace
    @Environment(Entitlements.self) private var entitlements
    @AppStorage private var order: String

    init(title: String, place: @escaping (Item) -> MacPlace) {
        self.title = title
        self.place = place
        _order = AppStorage(wrappedValue: "", DirectoryStore.orderKey(Item.self))
    }

    var body: some View {
        let items: [Item] = DirectoryStore.ordered(order)
        Section(title) {
            ForEach(items) { item in
                MacSidebarRow(
                    title: label(item.entry.titleKey), icon: item.entry.icon, isLocked: item.isPro && !entitlements.hasPro
                )
                .tag(place(item))
                .help(L(item.entry.textKey))
                .accessibilityIdentifier(item.entry.titleKey)
            }
            .onMove { from, to in order = DirectoryStore.moved(items, from, to) }
        }
    }
}

private struct MacSidebarRow: View {
    let title: String
    let icon: String
    var isLocked = false
    /// Increased on the chosen row, which is filled with the accent colour.
    @Environment(\.backgroundProminence) private var prominence

    var body: some View {
        HStack(spacing: 8) {
            Icon(icon, size: 18).foregroundStyle(prominence == .increased ? Color.white : .accentColor)
            Text(title).lineLimit(1)
            Spacer(minLength: 0)
            if isLocked {
                Icon("ic_lock", size: 13).foregroundStyle(.tertiary).accessibilityHidden(false).accessibilityLabel(L("get_pro_short"))
            }
        }
    }
}

/// The menus, with the keys that Mac apps use.
struct MacCommands: Commands {
    let model: AppModel

    var body: some Commands {
        // There is one window, and nothing to make a new one of.
        CommandGroup(replacing: .newItem) {}
        CommandGroup(before: .sidebar) {
            Button(L("ios_home")) { model.place = .home }.keyboardShortcut("1")
            Button(L("learn_title")) { model.place = .learn }.keyboardShortcut("2")
            Button(L("search_elements")) { model.request = .search }.keyboardShortcut("f")
            Button(L("random_element")) { openRandomElement() }.keyboardShortcut("r")
            Button(L("account")) { model.request = .account }
            Divider()
        }
    }

    private func openRandomElement() {
        guard case .ready(let table) = model.state, let element = table.elements.randomElement() else { return }
        Usage.count(.randomElements)
        model.request = .element(element.key)
    }
}
#endif
