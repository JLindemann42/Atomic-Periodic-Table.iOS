import AtomicCore
import SwiftUI

@main @MainActor
struct AtomicApp: App {
    @State private var model: AppModel
    @State private var entitlements: Entitlements
    @State private var player: Player
    @State private var learn: LearnStore
    @State private var chat: ChatStore
    @State private var account: AccountStore
    @State private var purchases: PurchaseStore
    @Environment(\.scenePhase) private var phase
    @AppStorage(SettingsKey.theme) private var theme = Theme.system
    @AppStorage(SettingsKey.offline) private var isOffline = false

    init() {
        // Before anything is fetched.
        OfflineMode.prepareCache()
        let model = AppModel()
        let entitlements = Entitlements()
        let player = Player()
        let learn = LearnStore()
        let chat = ChatStore(entitlements: entitlements, player: player)
        let device = DeviceData(model: model, player: player, learn: learn, chat: chat)
        _model = State(initialValue: model)
        _entitlements = State(initialValue: entitlements)
        _player = State(initialValue: player)
        _learn = State(initialValue: learn)
        _chat = State(initialValue: chat)
        let account = AccountStore(device: device, entitlements: entitlements)
        _account = State(initialValue: account)
        _purchases = State(initialValue: PurchaseStore(entitlements: entitlements, account: account))
    }

    var body: some Scene {
        #if os(macOS)
        Window("Atomic", id: "main") {
            main(MacRootView()).frame(minWidth: 960, minHeight: 600)
        }
        .defaultSize(width: 1360, height: 880)
        .commands { MacCommands(model: model) }
        Settings {
            shared(TabStack { SettingsView() }).frame(width: 640, height: 660)
        }
        #else
        WindowGroup { main(RootView()) }
        #endif
    }

    /// The window that widgets open things in, which the Mac's settings are not.
    private func main(_ root: some View) -> some View {
        shared(root)
            .onOpenURL { url in
                if let link = WidgetLink(url) { model.open(link, chat: chat) }
            }
            .onChange(of: isOffline) {
                if isOffline {
                    Task { await OfflineMode.disconnect() }
                } else {
                    // What waited for it.
                    Task { await account.sync(isForced: true) }
                    Task { await learn.load() }
                }
            }
    }

    private var widgets: WidgetSharing { WidgetSharing(player: player, entitlements: entitlements, learn: learn) }

    private func leave() {
        account.leave()
        widgets.share()
    }

    private func shared(_ root: some View) -> some View {
        root
            .environment(model)
            .environment(entitlements)
            .environment(player)
            .environment(learn)
            .environment(chat)
            .environment(account)
            .environment(purchases)
            .preferredColorScheme(theme.colorScheme)
            .task { await model.load() }
            .task { await account.run() }
            .onChange(of: phase) {
                #if os(macOS)
                if phase != .active { leave() }
                #else
                if phase == .background { leave() }
                #endif
                if phase == .active {
                    // Before the sync, which then has them too.
                    widgets.takeAnswers()
                    Task { await account.sync() }
                }
            }
    }
}
