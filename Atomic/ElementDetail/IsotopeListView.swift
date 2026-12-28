import AtomicCore
import SwiftUI

struct IsotopeListView: View {
    let element: Element
    @State private var query = ""

    var body: some View {
        let isotopes = element.isotopes.filter { matches(query, $0.name) }
        List {
            ForEach(isotopes) { isotope in
                Section {
                    ValueRow(titleKey: "neutrons", value: isotope.neutrons)
                    ValueRow(titleKey: "atomic_mass", value: isotope.mass.map { "\($0) u" })
                    ValueRow(titleKey: "iso_half_life_colon", value: isotope.halfLife)
                    ValueRow(titleKey: "game_isotope_decay", value: decayText(isotope.decay))
                } header: {
                    // Headers are in capitals by default, and "HE-4" is no symbol.
                    Text(isotope.name).textCase(nil)
                }
            }
        }
        .emptySearch(isotopes.isEmpty)
        .tableSearch(text: $query, prompt: L("iso_search_hint"))
        .navigationTitle("\(element.name) – \(label("isotopes_title"))")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// The data's code in words, or the code itself for the rare ones, "2EC".
    private func decayText(_ code: String?) -> String? {
        guard let code else { return nil }
        return switch code.lowercased() {
        case "α", "a", "alpha": L("decay_alpha")
        case "b-": L("decay_beta_minus")
        case "b+": L("decay_beta_plus")
        case "ec", "ε", "e- capture", "e-capture": L("decay_electron_capture")
        case "p": L("decay_proton_emission")
        case "n": L("decay_neutron_emission")
        case "sf": L("decay_spontaneous_fission")
        case "stable": L("ai_nfpa_instability_0")
        default: code
        }
    }
}

struct IonizationDetailView: View {
    let element: Element

    var body: some View {
        List {
            ForEach(Array(element.ionizationEnergies.enumerated()), id: \.offset) { index, energy in
                LabeledContent("\(index + 1)", value: energy)
            }
        }
        .navigationTitle("\(element.name) – \(label("ionization_energies_colon"))")
        .navigationBarTitleDisplayMode(.inline)
    }
}
