import AtomicCore
import SwiftUI

struct SettingsView: View {
    @Environment(Entitlements.self) private var entitlements
    @Environment(\.openURL) private var openURL
    @AppStorage(SettingsKey.theme) private var theme = Theme.system
    @AppStorage(SettingsKey.temperatureUnit) private var temperature = TemperatureUnit.kelvin
    @AppStorage(SettingsKey.offline) private var isOffline = false

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "---"
    }

    var body: some View {
        Form {
            Section {
                Picker(label("themes"), selection: $theme) {
                    ForEach(Theme.allCases) { Text(label($0.titleKey)).tag($0) }
                }
                TemperatureUnitPicker(selection: $temperature)
                // iOS keeps each app's language in the Settings app.
                Button(label("language_title")) {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
            }
            Section {
                Toggle(label("offline_mode"), isOn: $isOffline)
            } footer: {
                Text(L("offline_mode_desc"))
            }
            Section {
                NavigationLink(value: Route.pro) { Text(label("pro_version")) }
            }
            Section(label("about_title")) {
                LabeledContent(label("current_version"), value: version)
                Link("jlindemann.se", destination: URL(string: "https://www.jlindemann.se/homepage")!)
            }
            #if DEBUG
            Section("Debug") {
                @Bindable var entitlements = entitlements
                Picker("Tier", selection: $entitlements.tier) {
                    ForEach(Tier.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
            }
            #endif
        }
        .navigationTitle(label("settings"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct TemperatureUnitPicker: View {
    @Binding var selection: TemperatureUnit

    var body: some View {
        Picker(label("unit_temperature"), selection: $selection) {
            Text(label("kelvin")).tag(TemperatureUnit.kelvin)
            Text(label("celsius")).tag(TemperatureUnit.celsius)
            Text(label("fahrenheit")).tag(TemperatureUnit.fahrenheit)
        }
    }
}

/// What PRO adds. Nothing can be bought yet, and the page says so rather than showing a button that does nothing.
struct ProView: View {
    @Environment(Entitlements.self) private var entitlements

    var body: some View {
        List {
            Section {
                Text(entitlements.hasPro ? L("member_already") : L("ios_purchases_unavailable"))
            }
            Section(label("pro_features_title")) {
                feature("pro_additional_data", "get_pro_element_text", "list.bullet.rectangle")
                feature("pro_additional_tables", "pro_additional_tables_descr", "tablecells")
                feature("pro_additional_visualisations", "pro_additional_visualisations_descr", "square.grid.3x3")
            }
        }
        .navigationTitle(label("pro_title"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func feature(_ titleKey: String, _ textKey: String, _ icon: String) -> some View {
        Label {
            VStack(alignment: .leading) {
                Text(label(titleKey)).font(.headline)
                Text(L(textKey)).font(.caption).foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: icon)
        }
    }
}
