import SwiftUI

/// The cards on the element page below the overview, which always comes first. The names and the standard order are
/// the same on every platform.
enum ElementCard: String, CaseIterable, Identifiable {
    case properties, temperatures, atomic, electromagnetic, thermodynamic, nuclear, hardness, additional, abundance
    case uses, grid, hazard, others

    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .properties: "properties"
        case .temperatures: "temperatures"
        case .atomic: "atomic_properties"
        case .electromagnetic: "electromagnetic_properties"
        case .thermodynamic: "thermodynamic_properties"
        case .nuclear: "nuclear_properties"
        case .hardness: "hardness_properties"
        case .additional: "element_more_title"
        case .abundance: "abundance_title"
        case .uses: "uses_title"
        case .grid: "grid_title"
        case .hazard: "hazard_title"
        case .others: "other_title"
        }
    }

    /// Every card once: those the user has ordered, "grid,atomic", and then any the setting does not know.
    static func ordered(_ setting: String) -> [ElementCard] {
        let known = setting.split(separator: ",").compactMap { ElementCard(rawValue: String($0)) }
        return known + allCases.filter { !known.contains($0) }
    }
}

struct CardOrderView: View {
    @AppStorage(SettingsKey.cardOrder) private var setting = ""

    var body: some View {
        List {
            ForEach(ElementCard.ordered(setting)) { Text(label($0.titleKey)) }.onMove { from, to in
                var cards = ElementCard.ordered(setting)
                cards.move(fromOffsets: from, toOffset: to)
                setting = cards.map(\.rawValue).joined(separator: ",")
            }
            .cardRows()
        }
        .pageSurface()
        #if os(iOS)
        .environment(\.editMode, .constant(.active))
        #endif
        .navigationTitle(L("settings_order_title"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button(L("ios_reset")) { withAnimation { setting = "" } }.disabled(setting.isEmpty)
        }
    }
}
