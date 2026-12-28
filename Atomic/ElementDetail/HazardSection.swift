import AtomicCore
import SwiftUI

/// The NFPA 704 ratings in words. PRO.
struct HazardSection: View {
    /// One per element shown.
    let hazards: [Hazard]

    private static let health = [
        "ai_nfpa_health_0", "ai_nfpa_health_1", "ai_nfpa_health_2", "ai_nfpa_health_3", "ai_nfpa_health_4",
    ]
    private static let fire = [
        "ai_nfpa_flammable_0", "ai_nfpa_flammable_1", "ai_nfpa_flammable_2", "ai_nfpa_flammable_3",
        "ai_nfpa_flammable_4",
    ]
    private static let instability = [
        "ai_nfpa_instability_0", "ai_nfpa_instability_1", "ai_nfpa_instability_2", "ai_nfpa_instability_3",
        "ai_nfpa_instability_4",
    ]

    var body: some View {
        Section(label("hazard_title")) {
            row("fire_hazard") { rating($0.flammability, Self.fire) }
            row("health_hazard") { rating($0.health, Self.health) }
            row("reactivity_hazard") { rating($0.instability, Self.instability) }
            row("specific_hazard") { special(of: $0) }
        }
    }

    private func row(_ titleKey: String, _ text: (Hazard) -> String) -> ValueRow {
        ValueRow(titleKey: titleKey, values: hazards.map(text), isPro: true)
    }

    private func rating(_ level: Int?, _ keys: [String]) -> String {
        guard let level, keys.indices.contains(level) else { return L("ai_nfpa_unrated") }
        return "\(level) – \(L(keys[level]))"
    }

    private func special(of hazard: Hazard) -> String {
        switch hazard.special {
        case "SA": "SA – \(L("ai_nfpa_special_sa"))"
        case "W": "W – \(L("ai_nfpa_special_w"))"
        case "OX": "OX – \(L("ai_nfpa_special_ox"))"
        case let other?: other
        // An element with no ratings at all has not been found harmless.
        case nil: hazard.isRated ? L("ai_nfpa_special_none") : L("ai_nfpa_unrated")
        }
    }
}
