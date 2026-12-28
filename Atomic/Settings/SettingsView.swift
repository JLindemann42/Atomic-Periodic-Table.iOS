import AtomicCore
import SwiftUI

/// Android's settings in Android's order, less those for what this app does not have.
struct SettingsView: View {
    @Environment(Entitlements.self) private var entitlements
    @Environment(\.openURL) private var openURL
    @AppStorage(SettingsKey.theme) private var theme = Theme.system
    @AppStorage(SettingsKey.offline) private var isOffline = false
    @State private var cacheSize = URLCache.shared.currentDiskUsage

    var body: some View {
        Form {
            Section {
                HStack {
                    site("Instagram", "https://www.instagram.com/jlindemanndev")
                    site("Facebook", "https://www.facebook.com/jlindemanndev")
                    site("Bluesky", "https://bsky.app/profile/jlindemanndev.bsky.social")
                    Spacer()
                    site(L("blog"), "https://www.jlindemann.se/homepage")
                }
                .font(.subheadline)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .buttonStyle(.borderless)
            }
            Section(label("personalization_settings")) {
                Picker(selection: $theme) {
                    ForEach(Theme.allCases) { Text(label($0.titleKey)).tag($0) }
                } label: {
                    Label(label("themes"), systemImage: "paintpalette")
                }
                link(.favouriteBar, "favorite_bar", "personalise_favorite_bar", "star")
                link(.units, "table_units", "customize_units_table", "ruler")
                // iOS keeps each app's language in the Settings app.
                Button {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                } label: {
                    described("language_title", "language_content", "globe")
                }
                .foregroundStyle(.primary)
            }
            Section(label("other_settings")) {
                Toggle(isOn: $isOffline) { described("offline_mode", "offline_mode_desc", "icloud.slash") }
                Button {
                    URLCache.shared.removeAllCachedResponses()
                    cacheSize = URLCache.shared.currentDiskUsage
                } label: {
                    LabeledContent {
                        Text(Int64(cacheSize).formatted(.byteCount(style: .file)))
                    } label: {
                        Label {
                            Text(label("clear_cache_title"))
                        } icon: {
                            Image(systemName: "trash").foregroundStyle(Color.accentColor)
                        }
                    }
                }
                .foregroundStyle(.primary)
                link(.report, "submit_title", "submit_text", "ladybug")
                link(.licences, "licenses_title", "licenses_text", "doc.text")
                link(.credits, "credits_title", "credits_text", "person.2")
                link(.about, "info_title", "info_text", "info.circle")
                web("git_title", "git_text", "chevron.left.forwardslash.chevron.right",
                    "https://github.com/JLindemann42/Atomic-Periodic-Table.Android")
                web("win_title", "win_text", "desktopcomputer", "https://apps.microsoft.com/detail/9NBT1TCW2CNT")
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
    }

    private func site(_ name: String, _ address: String) -> some View { Link(name, destination: URL(string: address)!) }

    private func described(_ titleKey: String, _ textKey: String, _ icon: String) -> some View {
        Label {
            VStack(alignment: .leading) {
                Text(label(titleKey))
                Text(L(textKey)).font(.caption).foregroundStyle(.secondary)
            }
        } icon: {
            // Said outright, because buttons and links would colour it like their text.
            Image(systemName: icon).foregroundStyle(Color.accentColor)
        }
    }

    private func link(_ route: Route, _ titleKey: String, _ textKey: String, _ icon: String) -> some View {
        NavigationLink(value: route) { described(titleKey, textKey, icon) }
    }

    private func web(_ titleKey: String, _ textKey: String, _ icon: String, _ address: String) -> some View {
        Link(destination: URL(string: address)!) {
            HStack {
                described(titleKey, textKey, icon)
                Spacer()
                Image(systemName: "arrow.up.right").font(.footnote.bold()).foregroundStyle(.tertiary)
            }
        }
        .foregroundStyle(.primary)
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
