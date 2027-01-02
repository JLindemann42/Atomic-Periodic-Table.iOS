import AtomicCore
import SwiftUI

/// What the bar under an element's picture can show, in the order it shows them. The names are the ones that all the
/// platforms share, because the choice goes with the account. Port of Android's `preferences/FavoriteBar.kt`.
struct FavouriteField: Identifiable {
    let id: String
    let titleKey: String
    /// The element data's own name for it.
    let field: String
    var isPro = false

    static let groups: [(titleKey: String, fields: [FavouriteField])] = [
        ("favorite_settings_general", [
            FavouriteField(id: "AtomicNumber", titleKey: "atomic_number", field: "element_atomic_number"),
            FavouriteField(id: "ElementAtomicWeight", titleKey: "atomic_weight", field: "element_atomicmass"),
            FavouriteField(id: "Phase", titleKey: "phase_stp", field: "element_phase"),
            FavouriteField(id: "ElementElectronegativity", titleKey: "electronegativity", field: "element_electronegativty"),
            FavouriteField(id: "ElementDensity", titleKey: "density", field: "element_density"),
            FavouriteField(id: "ElementBlock", titleKey: "block", field: "element_block"),
            FavouriteField(id: "ElementGroup", titleKey: "ai_group", field: "element_group"),
            FavouriteField(id: "ElementAppearance", titleKey: "appearance", field: "element_appearance"),
        ]),
        ("favorite_settings_temperatures", [
            FavouriteField(id: "BoilingPointKelvin", titleKey: "boiling_point_kelvin", field: "element_boiling_kelvin"),
            FavouriteField(id: "BoilingPointCelsius", titleKey: "boiling_point_celsius", field: "element_boiling_celsius"),
            FavouriteField(id: "BoilingPointFahrenheit", titleKey: "boiling_point_fahrenheit", field: "element_boiling_fahrenheit"),
            FavouriteField(id: "MeltingPointKelvin", titleKey: "melting_point_kelvin", field: "element_melting_kelvin"),
            FavouriteField(id: "MeltingPointCelsius", titleKey: "melting_point_celsius", field: "element_melting_celsius"),
            FavouriteField(id: "MeltingPointFahrenheit", titleKey: "melting_point_fahrenheit", field: "element_melting_fahrenheit"),
        ]),
        ("atomic_properties", [
            FavouriteField(id: "ElectronConfiguration", titleKey: "electron_configuration_colon", field: "element_electron_config"),
            FavouriteField(id: "IonCharge", titleKey: "ion_charge_colon", field: "element_ion_charge"),
            FavouriteField(id: "IonizationEnergies", titleKey: "ion", field: "element_ionization_energy1"),
            FavouriteField(id: "AtomicRadiusEmpirical", titleKey: "atomic_radius_empirical_colon", field: "element_atomic_radius_e"),
            FavouriteField(id: "AtomicRadiusCalculated", titleKey: "atomic_radius_calculated_colon", field: "element_atomic_radius"),
            FavouriteField(id: "CovalentRadius", titleKey: "covalent_radius_colon", field: "element_covalent_radius"),
            FavouriteField(id: "VanDerWallsRadius", titleKey: "van_der_waals_radius_colon", field: "element_van_der_waals"),
        ]),
        ("electromagnetic_properties", [
            FavouriteField(id: "ElectricalType", titleKey: "electrical_type", field: "electrical_type"),
            FavouriteField(id: "ElectricalResistivity", titleKey: "electrical_resistivity", field: "resistivity"),
            FavouriteField(id: "MagneticType", titleKey: "magnetic_type", field: "magnetic_type"),
            FavouriteField(id: "SuperconductingPoint", titleKey: "superconducting_point", field: "superconducting_point"),
        ]),
        ("thermodynamic_properties", [
            FavouriteField(id: "FusionHeat", titleKey: "fusion_heat", field: "element_fusion_heat"),
            FavouriteField(id: "SpecificHeatCapacity", titleKey: "specific_heat_capacity", field: "element_specific_heat_capacity"),
            FavouriteField(id: "VaporizationHeat", titleKey: "vaporization_heat", field: "element_vaporization_heat"),
        ]),
        ("nuclear_properties", [
            FavouriteField(id: "Radioactive", titleKey: "radioactive", field: "radioactive"),
            FavouriteField(id: "NeutronCrossSectional", titleKey: "neutron_cross_sectional", field: "neutron_cross_sectional"),
        ]),
        ("hardness_properties", [
            FavouriteField(id: "MohsHardness", titleKey: "mohs_hardness", field: "mohs_hardness", isPro: true),
            FavouriteField(id: "VickersHardness", titleKey: "vickers_hardness", field: "vickers_hardness", isPro: true),
            FavouriteField(id: "BrinellHardness", titleKey: "brinell_hardness", field: "brinell_hardness", isPro: true),
        ]),
        ("other_title", [
            FavouriteField(id: "CASNumber", titleKey: "cas_number", field: "cas_number"),
            FavouriteField(id: "EGNumber", titleKey: "eg_number", field: "eg_number"),
        ]),
    ]

    private static let all = groups.flatMap(\.fields)

    static let standard = "ElementAtomicWeight,Phase,ElementElectronegativity,ElementDensity"

    func value(of element: Element) -> String? { element[field: field].map(ElementFormat.superscripted) }

    /// Reads what the setting holds: the shown fields, separated by commas. A newer version of another app can have
    /// chosen some that are not known here.
    static func shown(in setting: String, hasPro: Bool) -> [FavouriteField] {
        let names = keys(in: setting)
        return all.filter { names.contains($0.id) && (hasPro || !$0.isPro) }
    }

    static func keys(in setting: String) -> [String] { setting.split(separator: ",").map(String.init) }

    // MARK: The account

    /// What the user has chosen, or nil when they never have. That is not the same as having chosen the standard: a
    /// device without a choice takes the account's.
    static var choice: FavouriteBarChoice? {
        let settings = UserDefaults.standard
        guard let shown = settings.string(forKey: SettingsKey.favouriteBar),
              settings.object(forKey: SettingsKey.favouriteBarEdited) != nil else { return nil }
        return FavouriteBarChoice(keys: keys(in: shown), edited: Int64(settings.integer(forKey: SettingsKey.favouriteBarEdited)))
    }

    static func keep(_ choice: FavouriteBarChoice) {
        UserDefaults.standard.set(choice.keys.joined(separator: ","), forKey: SettingsKey.favouriteBar)
        UserDefaults.standard.set(Int(choice.edited), forKey: SettingsKey.favouriteBarEdited)
    }
}

struct FavouriteBar: View {
    let element: Element
    @AppStorage(SettingsKey.favouriteBar) private var setting = FavouriteField.standard
    @Environment(Entitlements.self) private var entitlements
    @Environment(\.push) private var push

    var body: some View {
        HStack {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 16) {
                    ForEach(FavouriteField.shown(in: setting, hasPro: entitlements.hasPro)) { field in
                        HStack(spacing: 4) {
                            Text("\(label(field.titleKey)):").fontWeight(.semibold)
                            Text(field.value(of: element) ?? "---").foregroundStyle(.secondary)
                        }
                    }
                }
                .font(.subheadline)
                .padding(.leading)
            }
            .contentMargins(.all, 0, for: .scrollContent)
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
    @Environment(Entitlements.self) private var entitlements
    @Environment(AccountStore.self) private var account

    var body: some View {
        CardForm {
            ForEach(FavouriteField.groups, id: \.titleKey) { group in
                Section(label(group.titleKey)) { ForEach(group.fields) { row($0) } }
            }
        }
        .navigationTitle(L("favorite_settings_title"))
    }

    @ViewBuilder private func row(_ field: FavouriteField) -> some View {
        if field.isPro && !entitlements.hasPro {
            ValueRow(titleKey: field.titleKey, values: [nil], isPro: true)
        } else {
            Toggle(label(field.titleKey), isOn: Binding {
                FavouriteField.keys(in: setting).contains(field.id)
            } set: { isShown in
                let others = FavouriteField.keys(in: setting).filter { $0 != field.id }
                FavouriteField.keep(FavouriteBarChoice(
                    keys: isShown ? others + [field.id] : others, edited: Int64(Date.now.timeIntervalSince1970 * 1000)
                ))
                account.changed()
            })
        }
    }
}
