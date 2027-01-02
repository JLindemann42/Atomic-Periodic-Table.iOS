import AtomicCore
import SwiftUI

struct UnitSettingsView: View {
    @AppStorage(SettingsKey.temperatureUnit) private var temperature = TemperatureUnit.kelvin

    var body: some View {
        CardForm {
            Section(label("unit_temperature")) {
                TemperatureUnitPicker(selection: $temperature).pickerStyle(.segmented)
            }
        }
        .navigationTitle(L("activity_unit_title"))
    }
}

enum Mail {
    /// Opens a message in the user's own mail app, where they can read it and send it or not.
    static func toDeveloper(subject: String, body: String) -> URL? {
        var mail = URLComponents()
        mail.scheme = "mailto"
        mail.path = "jlindemann.dev@gmail.com"
        mail.queryItems = [URLQueryItem(name: "subject", value: subject), URLQueryItem(name: "body", value: body)]
        return mail.url
    }
}

enum AppInfo {
    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "---"
    }
}

/// Writes an e-mail to the developer, which the user sends from their own mail app.
struct ReportView: View {
    private enum Kind: String, CaseIterable, Identifiable {
        case data = "submit_data_i", bug = "submit_bug", question = "submit_question"
        var id: String { rawValue }
    }

    @State private var kind = Kind.data
    @State private var title = ""
    @State private var text = ""
    @Environment(\.openURL) private var openURL

    private var mail: URL? { Mail.toDeveloper(subject: "\(L(kind.rawValue)) \(title)", body: text) }

    var body: some View {
        CardForm {
            Section {
                Picker(L("submit_title"), selection: $kind) {
                    ForEach(Kind.allCases) { Text(L($0.rawValue)).tag($0) }
                }
                TextField(L("submit_issue"), text: $title)
                TextField(L("description"), text: $text, axis: .vertical).lineLimit(5...)
            }
            Section {
                Button { if let mail { openURL(mail) } } label: { Label { Text(L("submit_send")) } icon: { Icon("ic_send") } }
                    .disabled(title.isEmpty && text.isEmpty)
            }
        }
        .navigationTitle(L("submit_activity_title"))
    }
}

struct LicencesView: View {
    var body: some View {
        GroupedList {
            Section(L("app_name")) {
                Link("GNU GPL v3", destination: URL(string: "https://www.gnu.org/licenses/gpl-3.0.html")!)
            }
            Section(L("wikipedia_license")) { Text(L("wikipedia_license_text")).font(.caption) }
        }
        .navigationTitle(L("licenses_title"))
    }
}

struct CreditsView: View {
    var body: some View {
        GroupedList {
            person("credits_giancarlo", "credits_giancarlo_info", "https://x.com/ungiancarlo")
            person("credits_electro_boy", "credits_electro_boy_info", "https://github.com/ElectroBoy10")
        }
        .navigationTitle(L("credits_title"))
    }

    private func person(_ nameKey: String, _ textKey: String, _ address: String) -> some View {
        Link(destination: URL(string: address)!) {
            VStack(alignment: .leading) {
                Text(L(nameKey)).font(.headline)
                Text(L(textKey)).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .foregroundStyle(.primary)
    }
}

struct AboutView: View {
    private var version: String { AppInfo.version }

    var body: some View {
        GroupedList {
            VStack(spacing: 8) {
                Image("Logo").resizable().scaledToFit().frame(height: 96).accessibilityHidden(true)
                Text(L("about_app_name")).font(.title2.bold())
                Text(L("about_author_name")).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical)
            LabeledContent(label("current_version"), value: version)
        }
        .navigationTitle(L("info_title"))
    }
}
