import SwiftUI

enum SettingsKey {
    static let theme = "theme"
    static let temperatureUnit = "temperature_unit"
    static let displayMode = "display_mode"
    static let offline = "offline_mode"

    static func note(_ elementKey: String) -> String { "note.\(elementKey)" }
}

enum Theme: String, CaseIterable, Identifiable {
    case system, light, dark

    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .system: "system_default"
        case .light: "light"
        case .dark: "dark"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}
