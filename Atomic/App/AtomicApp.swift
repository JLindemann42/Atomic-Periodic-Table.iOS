import SwiftUI

@main @MainActor
struct AtomicApp: App {
    @State private var model = AppModel()
    @State private var entitlements = Entitlements()
    @AppStorage(SettingsKey.theme) private var theme = Theme.system

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .environment(entitlements)
                .preferredColorScheme(theme.colorScheme)
                .task { await model.load() }
        }
    }
}
