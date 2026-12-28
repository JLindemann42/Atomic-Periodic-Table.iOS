import SwiftUI

@main @MainActor
struct AtomicApp: App {
    @State private var model = AppModel()
    @State private var entitlements = Entitlements()
    @State private var player = Player()
    @State private var learn = LearnStore()
    @AppStorage(SettingsKey.theme) private var theme = Theme.system

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .environment(entitlements)
                .environment(player)
                .environment(learn)
                .preferredColorScheme(theme.colorScheme)
                .task { await model.load() }
        }
    }
}
