import AtomicCore
import SwiftUI

/// What slides up over the element page and the element tables.
enum ElementPanel: Identifiable {
    case isotopes(Element), ionization(Element), shells(Element), emission(Element)

    var id: String {
        switch self {
        case .isotopes(let element): "isotopes-\(element.key)"
        case .ionization(let element): "ionization-\(element.key)"
        case .shells(let element): "shells-\(element.key)"
        case .emission(let element): "emission-\(element.key)"
        }
    }

    @MainActor @ViewBuilder var content: some View {
        switch self {
        case .isotopes(let element):
            IsotopeList(element: element).panel(title: "\(element.name) – \(label("isotopes_title"))")
        case .ionization(let element):
            IonizationList(element: element).panel(title: "\(element.name) – \(label("ionization_energies_colon"))")
        case .shells(let element):
            ShellDetails(element: element).panel(title: label("electron_configuration_colon"))
        case .emission(let element):
            EmissionDetails(element: element).panel(title: label("emission_spectrum_colon"))
        }
    }
}

private struct ShellDetails: View {
    let element: Element

    var body: some View {
        List {
            ShellDiagram(symbol: element.symbol, shells: element.shells).frame(maxWidth: .infinity).frame(height: 280)
            ValueRow(titleKey: "electron_shell_colon", value: element[.shells])
            ValueRow(
                titleKey: "electron_configuration_colon",
                value: element[.electronConfiguration].map(ElementFormat.superscripted)
            )
        }
    }
}

private struct EmissionDetails: View {
    let element: Element

    var body: some View {
        List {
            VStack {
                RemoteImage(address: RemoteImage.emissionLines(of: element)).frame(maxWidth: .infinity).frame(height: 120)
                HStack {
                    ForEach([400, 500, 600, 700], id: \.self) { nanometres in
                        Text(verbatim: "\(nanometres) nm").frame(maxWidth: .infinity)
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                // Violet is at the left in every language.
                .environment(\.layoutDirection, .leftToRight)
            }
        }
    }
}

private struct IsotopeList: View {
    let element: Element

    var body: some View {
        List(element.isotopes) { isotope in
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

private struct IonizationList: View {
    let element: Element

    var body: some View {
        List(Array(element.ionizationEnergies.enumerated()), id: \.offset) { index, energy in
            LabeledContent("\(index + 1)", value: energy)
        }
    }
}

/// A picture from the Atomic site.
struct RemoteImage: View {
    let address: String

    static func photo(of element: Element) -> String {
        "https://jlindemann.se/atomic/element_images/\(element.englishName).jpg"
    }

    static func emissionLines(of element: Element) -> String {
        "https://www.jlindemann.se/atomic/emission_lines/\(element.symbol).gif"
    }

    var body: some View {
        AsyncImage(url: URL(string: address)) { phase in
            switch phase {
            case .success(let image): image.resizable().scaledToFit()
            case .failure: Label(L("no_image"), systemImage: "photo").foregroundStyle(.secondary)
            default: ProgressView()
            }
        }
        .accessibilityHidden(true)
    }
}
