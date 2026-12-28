import AtomicCore
import SwiftUI

/// Android's settings in Android's order, less those for what this app does not have.
struct SettingsView: View {
    @Environment(Entitlements.self) private var entitlements
    @Environment(\.openURL) private var openURL
    @AppStorage(SettingsKey.theme) private var theme = Theme.system
    @AppStorage(SettingsKey.offline) private var isOffline = false
    @State private var cacheSize = URLCache.shared.currentDiskUsage

    /// The system keeps each app's language in its own settings.
    private static var languageSettings: String {
        #if os(macOS)
        "x-apple.systempreferences:com.apple.Localization-Settings.extension"
        #else
        UIApplication.openSettingsURLString
        #endif
    }

    var body: some View {
        GroupedList {
            Section {
                HStack {
                    site("Instagram", "ic_instagram_outline", "https://www.instagram.com/jlindemanndev")
                    site("Facebook", "ic_facebook_outline", "https://www.facebook.com/jlindemanndev")
                    site("Bluesky", "ic_bluesky", "https://bsky.app/profile/jlindemanndev.bsky.social")
                    site(L("blog"), "ic_blog", "https://www.jlindemann.se/homepage")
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
                    Label { Text(label("themes")) } icon: { Icon("ic_themes").foregroundStyle(Color.accentColor) }
                }
                link(.favouriteBar, "favorite_bar", "personalise_favorite_bar", "ic_star")
                link(.cardOrder, "detail_card_order", "customize_detail_card_order", "ic_alphab")
                link(.units, "table_units", "customize_units_table", "ic_unit")
                Button {
                    if let url = URL(string: Self.languageSettings) { openURL(url) }
                } label: {
                    described("language_title", "language_content", "ic_language")
                }
                .foregroundStyle(.primary)
            }
            Section(label("other_settings")) {
                Toggle(isOn: $isOffline) { described("offline_mode", "offline_mode_desc", "ic_data") }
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
                            Icon("ic_close").foregroundStyle(Color.accentColor)
                        }
                    }
                }
                .foregroundStyle(.primary)
                link(.report, "submit_title", "submit_text", "ic_bug")
                link(.licences, "licenses_title", "licenses_text", "ic_toc")
                link(.credits, "credits_title", "credits_text", "ic_credits")
                link(.about, "info_title", "info_text", "ic_info")
                web("git_title", "git_text", "ic_github",
                    "https://github.com/JLindemann42/Atomic-Periodic-Table.Android")
                web("win_title", "win_text", "ic_windows", "https://apps.microsoft.com/detail/9NBT1TCW2CNT")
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

    private func site(_ name: String, _ icon: String, _ address: String) -> some View {
        Link(destination: URL(string: address)!) {
            VStack(spacing: 4) {
                Icon(icon).foregroundStyle(Color.accentColor)
                Text(name).font(.caption)
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func described(_ titleKey: String, _ textKey: String, _ icon: String) -> some View {
        Label {
            VStack(alignment: .leading) {
                Text(label(titleKey))
                Text(L(textKey)).font(.caption).foregroundStyle(.secondary)
            }
        } icon: {
            // Said outright, because buttons and links would colour it like their text.
            Icon(icon).foregroundStyle(Color.accentColor)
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
                Icon("ic_open", size: 18).foregroundStyle(.tertiary)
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
