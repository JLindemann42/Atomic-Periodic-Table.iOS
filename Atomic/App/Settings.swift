import SwiftUI

enum SettingsKey {
    static let theme = "theme"
    static let temperatureUnit = "temperature_unit"
    static let displayMode = "display_mode"
    static let offline = "offline_mode"
    static let searchOrder = "search_order"
    static let isotopeOrder = "isotope_order"
    static let cardOrder = "card_order"
    static let favouriteBar = "favourite_bar_keys"
    /// When the bar's fields were chosen, in milliseconds since 1970.
    static let favouriteBarEdited = "favourite_bar_edited"
    static let announcedBonus = "announced_bonus"
    /// The element that was opened last, by its key.
    static let lastElement = "last_element"
    static let introductionShown = "introduction_shown"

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
