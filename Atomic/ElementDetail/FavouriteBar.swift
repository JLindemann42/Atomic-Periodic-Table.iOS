import AtomicCore
import SwiftUI

/// What the bar under an element's picture can show, in the order it shows them.
enum FavouriteField: String, CaseIterable, Identifiable {
    case molarMass, phase, density, electronegativity, boiling, melting, radiusEmpirical, radiusCalculated
    case covalentRadius, vanDerWaalsRadius, resistivity, fusionHeat, specificHeat, vaporizationHeat, radioactive

    var id: String { rawValue }

    static let standard = "molarMass,phase,electronegativity"

    var titleKey: String {
        switch self {
        case .molarMass: "atomic_mass"
        case .phase: "phase_stp"
        case .density: "density"
        case .electronegativity: "electronegativity"
        case .boiling: "boiling_point"
        case .melting: "melting_point"
        case .radiusEmpirical: "atomic_radius_empirical_colon"
        case .radiusCalculated: "atomic_radius_calculated_colon"
        case .covalentRadius: "covalent_radius_colon"
        case .vanDerWaalsRadius: "van_der_waals_radius_colon"
        case .resistivity: "electrical_resistivity"
        case .fusionHeat: "fusion_heat"
        case .specificHeat: "specific_heat_capacity"
        case .vaporizationHeat: "vaporization_heat"
        case .radioactive: "radioactive"
        }
    }

    /// Its name in the settings, "Show Density".
    var settingKey: String {
        switch self {
        case .molarMass: "show_molar_mass"
        case .phase: "show_stp_phase"
        case .density: "show_density"
        case .electronegativity: "show_electronegativity"
        case .boiling: "show_boiling_point"
        case .melting: "show_melting_point"
        case .radiusEmpirical: "show_atomic_radius_empirical"
        case .radiusCalculated: "show_atomic_radius_calculated"
        case .covalentRadius: "show_covalent_radius"
        case .vanDerWaalsRadius: "show_van_der_waals_radius"
        case .resistivity: "show_resistivity"
        case .fusionHeat: "show_fusion_heat"
        case .specificHeat: "show_specific_heat_capacity"
        case .vaporizationHeat: "show_vaporization_heat"
        case .radioactive: "show_if_radioactive"
        }
    }

    func value(of element: Element, in unit: TemperatureUnit) -> String? {
        let property: ElementProperty
        switch self {
        case .boiling: return element.point(.boiling, in: unit)
        case .melting: return element.point(.melting, in: unit)
        case .molarMass: property = .atomicMass
        case .phase: property = .phase
        case .density: property = .density
        case .electronegativity: property = .electronegativity
        case .radiusEmpirical: property = .atomicRadiusEmpirical
        case .radiusCalculated: property = .atomicRadius
        case .covalentRadius: property = .covalentRadius
        case .vanDerWaalsRadius: property = .vanDerWaalsRadius
        case .resistivity: property = .resistivity
        case .fusionHeat: property = .fusionHeat
        case .specificHeat: property = .specificHeat
        case .vaporizationHeat: property = .vaporizationHeat
        case .radioactive: property = .radioactive
        }
        return element[property].map(ElementFormat.superscripted)
    }

    /// Reads what the setting holds: the shown fields, separated by commas.
    static func shown(in setting: String) -> [FavouriteField] {
        let names = Set(setting.split(separator: ",").map(String.init))
        return allCases.filter { names.contains($0.rawValue) }
    }
}

struct FavouriteBar: View {
    let element: Element
    @AppStorage(SettingsKey.favouriteBar) private var setting = FavouriteField.standard
    @AppStorage(SettingsKey.temperatureUnit) private var temperature = TemperatureUnit.kelvin
    @Environment(\.push) private var push

    var body: some View {
        HStack {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 16) {
                    ForEach(FavouriteField.shown(in: setting)) { field in
                        HStack(spacing: 4) {
                            Text("\(label(field.titleKey)):").fontWeight(.semibold)
                            Text(field.value(of: element, in: temperature) ?? "---").foregroundStyle(.secondary)
                        }
                    }
                }
                .font(.subheadline)
                .padding(.leading)
            }
            .contentMargins(.horizontal, 0, for: .scrollContent)
            Button { push(.favouriteBar) } label: { Icon("ic_edit", size: 20).foregroundStyle(Color.accentColor) }
                .buttonStyle(.borderless)
                .accessibilityLabel(L("personalise_favorite_bar"))
                .padding(.trailing)
        }
        .padding(.vertical, 12)
    }
}

struct FavouriteBarSettingsView: View {
    @AppStorage(SettingsKey.favouriteBar) private var setting = FavouriteField.standard
    @AppStorage(SettingsKey.temperatureUnit) private var temperature = TemperatureUnit.kelvin

    var body: some View {
        Form {
            section("favorite_settings_general", [.molarMass, .phase, .electronegativity, .density])
            Section(label("favorite_settings_temperatures")) {
                TemperatureUnitPicker(selection: $temperature).pickerStyle(.segmented)
                toggle(.boiling)
                toggle(.melting)
            }
            section(
                "favorite_settings_atomic_properties",
                [.radiusEmpirical, .radiusCalculated, .covalentRadius, .vanDerWaalsRadius]
            )
            section("favorite_settings_electromagnetic", [.resistivity])
            section("favorite_settings_thermodynamics", [.fusionHeat, .specificHeat, .vaporizationHeat])
            section("favorite_settings_nuclear", [.radioactive])
        }
        .navigationTitle(L("favorite_settings_title"))
    }

    private func section(_ titleKey: String, _ fields: [FavouriteField]) -> some View {
        Section(label(titleKey)) { ForEach(fields) { toggle($0) } }
    }

    private func toggle(_ field: FavouriteField) -> some View {
        Toggle(label(field.settingKey), isOn: Binding {
            FavouriteField.shown(in: setting).contains(field)
        } set: { isShown in
            let others = FavouriteField.shown(in: setting).filter { $0 != field }
            setting = (isShown ? others + [field] : others).map(\.rawValue).joined(separator: ",")
        })
    }
}
