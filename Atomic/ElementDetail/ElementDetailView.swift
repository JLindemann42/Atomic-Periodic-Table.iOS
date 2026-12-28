import AtomicCore
import SwiftUI

/// Everything about one element. The buttons at the bottom step through the table without growing the stack.
struct ElementDetailView: View {
    @State private var key: String

    init(key: String) { _key = State(initialValue: key) }

    var body: some View {
        WithElements { table in
            if let element = table.element(key: key) {
                ElementPage(element: element)
                    // A new page for each element, so that it starts at the top with its own note.
                    .id(element.key)
                    .toolbar {
                        ToolbarItemGroup(placement: .bottomBar) {
                            step(to: table.neighbour(of: element, offset: -1), isForward: false)
                            Spacer()
                            step(to: table.neighbour(of: element, offset: 1), isForward: true)
                        }
                    }
            }
        }
    }

    @ViewBuilder private func step(to neighbour: Element?, isForward: Bool) -> some View {
        if let neighbour {
            Button { key = neighbour.key } label: {
                // Not a Label: a toolbar shows only its icon.
                HStack(spacing: 4) {
                    if !isForward { Image(systemName: "chevron.backward") }
                    Text(neighbour.name)
                    if isForward { Image(systemName: "chevron.forward") }
                }
            }
            .accessibilityLabel(neighbour.name)
        }
    }
}

private struct ElementPage: View {
    let element: Element

    @AppStorage(SettingsKey.offline) private var isOffline = false
    @AppStorage(SettingsKey.temperatureUnit) private var temperature = TemperatureUnit.kelvin
    @AppStorage private var note: String

    init(element: Element) {
        self.element = element
        _note = AppStorage(wrappedValue: "", SettingsKey.note(element.key))
    }

    var body: some View {
        List {
            header
            overview
            temperatures
            atomic
            thermodynamic
            electromagnetic
            nuclear
            hardness
            grid
            abundance
            HazardSection(hazard: Hazard(element))
            Section(label("other_title")) {
                ValueRow(titleKey: "cas_number", value: element[.casNumber])
                ValueRow(titleKey: "eg_number", value: element[.egNumber])
            }
            Section(label("take_notes_for_element")) {
                TextField(label("notes_placeholder"), text: $note, axis: .vertical).lineLimit(3...)
            }
        }
        .navigationTitle(element.name)
        .navigationBarTitleDisplayMode(.inline)
    }

    /// The value as the data writes it, with real superscripts.
    private func value(_ property: ElementProperty) -> String? {
        element[property].map(ElementFormat.superscripted)
    }

    private func row(_ titleKey: String, _ property: ElementProperty, isPro: Bool = false) -> ValueRow {
        ValueRow(titleKey: titleKey, value: value(property), isPro: isPro)
    }

    @ViewBuilder private var header: some View {
        Section {
            HStack(spacing: 16) {
                SymbolBadge(element: element)
                VStack(alignment: .leading) {
                    Text(element.name).font(.title2.bold())
                    if let group = element[.group] { Text(group).foregroundStyle(.secondary) }
                }
            }
            if !isOffline {
                RemoteImage(address: "https://jlindemann.se/atomic/element_images/\(element.englishName).jpg")
                    .frame(maxWidth: .infinity)
                    .frame(height: 200)
            }
        }
        if let description = element[.description] {
            Section(label("element_description_title")) {
                Text(description).textSelection(.enabled)
                WikipediaLink(address: element[.wikipedia])
            }
        }
    }

    private var overview: some View {
        Section(label("overview")) {
            ValueRow(titleKey: "english_name_colon", value: element.englishName)
            ValueRow(titleKey: "atomic_number", value: String(element.number))
            row("atomic_weight", .atomicMass)
            row("appearance", .appearance)
            row("year_discovered", .year)
            row("discovered_by", .discoveredBy)
            row("density", .density)
            row("block", .block)
            row("phase_stp", .phase)
            row("protons", .protons)
            row("neutrons", .neutrons)
            row("element_electrons", .electrons)
        }
    }

    private var temperatures: some View {
        Section(label("temperatures")) {
            TemperatureUnitPicker(selection: $temperature).pickerStyle(.segmented)
            ValueRow(titleKey: "melting_point", value: element.point(.melting, in: temperature))
            ValueRow(titleKey: "boiling_point", value: element.point(.boiling, in: temperature))
        }
    }

    private var atomic: some View {
        Section(label("atomic_properties")) {
            if !element.shells.isEmpty {
                VStack(alignment: .leading) {
                    Text(label("electron_shell_colon"))
                    ShellDiagram(symbol: element.symbol, shells: element.shells)
                        .frame(maxWidth: .infinity)
                        .frame(height: 240)
                }
            }
            row("electron_configuration_colon", .electronConfiguration)
            row("ion_charge_colon", .ionCharge)
            ValueRow(titleKey: "oxidation_states_colon", value: oxidationStates)
            row("electronegativity", .electronegativity)
            row("electronegativity_allen_colon", .electronegativityAllen)
            row("electron_affinity_colon", .electronAffinity, isPro: true)
            NavigationLink(value: Route.ionization(element.key)) {
                LabeledContent(label("ionization_energies_colon"), value: element.ionizationEnergies.first ?? "---")
            }
            .disabled(element.ionizationEnergies.isEmpty)
            row("atomic_radius_empirical_colon", .atomicRadiusEmpirical)
            row("atomic_radius_calculated_colon", .atomicRadius)
            row("covalent_radius_colon", .covalentRadius)
            row("van_der_waals_radius_colon", .vanDerWaalsRadius)
        }
    }

    private var oxidationStates: String? {
        let states = element.oxidationStates
        return states.isEmpty ? nil : states.map { $0 > 0 ? "+\($0)" : "\($0)" }.joined(separator: ", ")
    }

    private var thermodynamic: some View {
        Section(label("thermodynamic_properties")) {
            row("fusion_heat", .fusionHeat)
            row("vaporization_heat", .vaporizationHeat)
            row("specific_heat_capacity", .specificHeat)
            row("molar_heat_capacity_colon", .molarHeatCapacity)
            row("molar_volume_colon", .molarVolume)
            row("thermal_conductivity_colon", .thermalConductivity)
            row("thermal_expansion_colon", .thermalExpansion)
        }
    }

    private var electromagnetic: some View {
        Section(label("electromagnetic_properties")) {
            if !isOffline {
                VStack(alignment: .leading) {
                    Text(label("emission_spectrum_colon"))
                    RemoteImage(address: "https://www.jlindemann.se/atomic/emission_lines/\(element.symbol).gif")
                        .frame(maxWidth: .infinity)
                        .frame(height: 60)
                }
            }
            row("electrical_type", .electricalType)
            row("electrical_resistivity", .resistivity)
            row("magnetic_type", .magneticType)
            // The data leaves this one's unit out.
            ValueRow(titleKey: "superconducting_point", value: element[.superconductingPoint].map { "\($0) K" })
            row("work_function_colon", .workFunction)
            row("curie_point_colon", .curiePoint, isPro: true)
            row("neel_point_colon", .neelPoint, isPro: true)
            row("refractive_index_colon", .refractiveIndex, isPro: true)
        }
    }

    private var nuclear: some View {
        Section(label("nuclear_properties")) {
            row("radioactive", .radioactive)
            row("neutron_cross_sectional", .neutronCrossSection)
            NavigationLink(value: Route.isotopes(element.key)) {
                LabeledContent(label("isotopes_title"), value: String(element.isotopes.count))
            }
            .disabled(element.isotopes.isEmpty)
        }
    }

    private var hardness: some View {
        Section(label("hardness_properties")) {
            row("mohs_hardness", .mohs, isPro: true)
            row("vickers_hardness", .vickers, isPro: true)
            row("brinell_hardness", .brinell, isPro: true)
            ValueRow(titleKey: "element_speed_sound", value: speedOfSound, isPro: true)
            row("youngs_modulus", .youngModulus, isPro: true)
            row("shear_modulus", .shearModulus, isPro: true)
            row("bulk_modulus", .bulkModulus, isPro: true)
            row("poissons_ratio", .poissonRatio, isPro: true)
        }
    }

    /// One line per phase it was measured in, marked with the state symbols of chemical equations.
    private var speedOfSound: String? {
        let phases: [(mark: String, property: ElementProperty)] =
            [("(s)", .soundSolid), ("(l)", .soundLiquid), ("(g)", .soundGas)]
        let lines = phases.compactMap { phase in value(phase.property).map { "\(phase.mark) \($0)" } }
        return lines.isEmpty ? nil : lines.joined(separator: "\n")
    }

    private var grid: some View {
        Section(label("grid_title")) {
            row("crystal_structure", .crystalStructure)
            ValueRow(titleKey: "grid_parameters", value: element.latticeConstants)
            ValueRow(titleKey: "debye_temperature_low_temperature_limit", value: element.debyeTemperature.low)
            ValueRow(titleKey: "debye_temperature_room_temperature", value: element.debyeTemperature.room)
            row("space_group_name_colon", .spaceGroupName, isPro: true)
            row("space_group_number_colon", .spaceGroupNumber, isPro: true)
        }
    }

    private var abundance: some View {
        Section(label("abundance_title")) {
            ForEach(Abundance.allCases) { place in
                ValueRow(titleKey: place.titleKey, value: place.text(for: element))
            }
        }
    }
}

private extension Abundance {
    var titleKey: String {
        switch self {
        case .earthCrust: "abundance_earth_crust"
        case .earthSoils: "abundance_earth_soils"
        case .urbanSoils: "abundance_urban_soil"
        case .seaWater: "abundance_sea_water"
        case .crustalRocks: "abundance_crustal_rocks"
        case .sun: "abundance_sun"
        case .solarSystem: "abundance_solar_system"
        case .meteorites: "abundance_meteorites"
        case .humanBody: "abundance_human_body"
        }
    }

    func text(for element: Element) -> String? {
        switch value(in: element) {
        case .missing: nil
        case .trace: L("ai_value_trace")
        case .complete(let text): text
        case .bare(let number): "\(number) \(L(unitKey))"
        }
    }
}

/// A picture from the Atomic site.
private struct RemoteImage: View {
    let address: String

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
