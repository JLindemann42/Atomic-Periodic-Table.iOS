import SwiftUI

@main @MainActor
struct AtomicApp: App {
    @State private var model = AppModel()
    @State private var entitlements = Entitlements()
    @State private var player = Player()
    @State private var learn = LearnStore()
    @AppStorage(SettingsKey.theme) private var theme = Theme.system

    var body: some Scene {
        #if os(macOS)
        Window("Atomic", id: "main") {
            shared(MacRootView()).frame(minWidth: 860, minHeight: 580)
        }
        .defaultSize(width: 1360, height: 880)
        .commands { MacCommands(model: model) }
        Settings {
            shared(TabStack { SettingsView() }).frame(width: 640, height: 660)
        }
        #else
        WindowGroup { shared(RootView()) }
        #endif
    }

    private func shared(_ root: some View) -> some View {
        root
            .environment(model)
            .environment(entitlements)
            .environment(player)
            .environment(learn)
            .preferredColorScheme(theme.colorScheme)
            .task { await model.load() }
    }
}
