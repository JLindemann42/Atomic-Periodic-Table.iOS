import AtomicCore
import SwiftUI

/// Everything about one element, or about two side by side. The arrows on the picture step through the table
/// without growing the stack.
struct ElementDetailView: View {
    @State private var key: String
    @State private var otherKey: String?
    @State private var isChoosingOther = false
    @State private var panel: ElementPanel?
    @Environment(Entitlements.self) private var entitlements
    @Environment(\.openURL) private var openURL
    @Environment(\.push) private var push

    init(key: String) { _key = State(initialValue: key) }

    var body: some View {
        WithElements { table in
            if let element = table.element(key: key) {
                let other = otherKey.flatMap { table.element(key: $0) }
                ElementPage(
                    elements: [element] + (other.map { [$0] } ?? []), table: table, step: { key = $0.key },
                    show: { panel = $0 }
                )
                // A new page for each element, so that it starts at the top.
                .id([key, otherKey])
                .navigationTitle([element.name, other?.name].compactMap { $0 }.joined(separator: " – "))
                .toolbar { if other == nil { buttons(for: element) } }
                .modifier(FloatingButton(isComparing: other != nil, element: key) { otherKey = nil })
                .sheet(item: $panel) { $0.content }
                .sheet(isPresented: $isChoosingOther) {
                    ComparisonPicker(elements: table.elements.filter { $0.key != key }) { otherKey = $0.key }
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: key, initial: true) {
            Usage.count(.elements)
            UserDefaults.standard.set(key, forKey: SettingsKey.lastElement)
        }
    }

    private func buttons(for element: Element) -> some ToolbarContent {
        ToolbarItemGroup(placement: .topBarTrailing) {
            Button {
                if entitlements.hasProPlus { isChoosingOther = true } else { push(.pro) }
            } label: {
                Label(L("select_element_to_compare"), image: "ic_compare")
            }
            Button {
                if let url = element[.wikipedia].flatMap(URL.init(string:)) { openURL(url) }
            } label: {
                Label("Wikipedia", image: "ic_wikipedia_logo")
            }
            .disabled(element[.wikipedia] == nil)
            Button { panel = .isotopes(element) } label: { Label(L("isotopes_title"), image: "ic_isotopes") }
                .disabled(element.isotopes.isEmpty)
        }
    }
}

/// Ask Atomic at the corner, or the way out of a comparison.
private struct FloatingButton: ViewModifier {
    let isComparing: Bool
    /// The element shown, by its key.
    let element: String
    let exit: () -> Void

    func body(content: Content) -> some View {
        content.floatingButtons {
            if isComparing {
                Button(action: exit) { Label(L("exit_compare_mode"), systemImage: "xmark") }
                    .glassButton()
                    .buttonBorderShape(.capsule)
                    .controlSize(.large)
            } else {
                AskAtomicButton(isCompact: true, place: ChatPlace(element: element))
            }
        }
    }
}

private struct ComparisonPicker: View {
    let elements: [Element]
    let choose: (Element) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List(elements) { element in
            Button {
                choose(element)
                dismiss()
            } label: {
                HStack(spacing: 12) {
                    SymbolBadge(element: element)
                    Text(element.name)
                }
            }
            .foregroundStyle(.primary)
        }
        .panel(title: L("select_element_to_compare"))
    }
}

/// The sections, in Android's order.
private struct ElementPage: View {
    /// One, or two to compare.
    let elements: [Element]
    let table: ElementTable
    let step: (Element) -> Void
    let show: (ElementPanel) -> Void

    @AppStorage(SettingsKey.offline) private var isOffline = false
    @AppStorage(SettingsKey.cardOrder) private var cardOrder = ""
    @Environment(\.pageWidth) private var width
    @Environment(\.push) private var push

    private var isComparing: Bool { elements.count > 1 }

    var body: some View {
        if width.hasTwoParts && !isComparing {
            // The picture and the overview stay beside the cards.
            HStack(spacing: 0) {
                GroupedList {
                    header
                    overview
                }
                .frame(width: min(max(width.points * 0.36, 340), 460))
                GroupedList { cards }
            }
            .background(Color(platform: .systemGroupedBackground))
        } else {
            GroupedList {
                header
                overview
                cards
            }
            .textPage()
        }
    }

    @ViewBuilder private var cards: some View {
        ForEach(ElementCard.ordered(cardOrder)) { section(for: $0) }
        Section {
            Button { push(.report) } label: { Label { Text(L("submit_data_issue")) } icon: { Icon("ic_bug") } }
        }
    }

    // MARK: Rows

    private func row(_ titleKey: String, isPro: Bool = false, _ value: (Element) -> String?) -> ValueRow {
        ValueRow(titleKey: titleKey, values: elements.map(value), isPro: isPro)
    }

    /// The value as the data writes it, with real superscripts.
    private func row(_ titleKey: String, _ property: ElementProperty, isPro: Bool = false) -> ValueRow {
        row(titleKey, isPro: isPro) { $0[property].map(ElementFormat.superscripted) }
    }

    /// A row that opens a panel, except in a comparison, where there would be two to open.
    @ViewBuilder private func row<Content: View>(
        opening panel: @escaping (Element) -> ElementPanel, @ViewBuilder content: () -> Content
    ) -> some View {
        if isComparing {
            content()
        } else {
            Button { show(panel(elements[0])) } label: {
                HStack {
                    // Text that can be selected would take the taps.
                    content().allowsHitTesting(false)
                    Image(systemName: "chevron.up").font(.footnote.bold()).foregroundStyle(.tertiary)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
    }

    /// Something for each element, side by side.
    private func sideBySide<Content: View>(
        spacing: CGFloat = 12, @ViewBuilder _ content: @escaping (Element) -> Content
    ) -> some View {
        HStack(alignment: .top, spacing: spacing) {
            ForEach(elements) { content($0).frame(maxWidth: .infinity) }
        }
    }

    // MARK: Sections

    @ViewBuilder private func section(for card: ElementCard) -> some View {
        switch card {
        case .properties: properties
        case .temperatures: temperatures
        case .atomic: atomic
        case .electromagnetic: electromagnetic
        case .thermodynamic: thermodynamic
        case .nuclear: nuclear
        case .hardness: hardness
        case .additional: additional
        case .abundance: abundance
        case .grid: grid
        case .hazard: HazardSection(hazards: elements.map { Hazard($0) })
        case .others:
            Section(label(card.titleKey)) {
                row("cas_number", .casNumber)
                row("eg_number", .egNumber)
            }
        }
    }

    @ViewBuilder private var header: some View {
        Section {
            sideBySide(spacing: 2) { picture(of: $0) }
                .frame(height: isComparing ? 160 : 240)
                .overlay {
                    if !isComparing {
                        HStack {
                            stepButton(-1, "chevron.backward")
                            Spacer()
                            stepButton(1, "chevron.forward")
                        }
                        .padding(.horizontal, 12)
                    }
                }
                .listRowInsets(EdgeInsets())
                .listRowSeparator(.hidden)
            if !isComparing { FavouriteBar(element: elements[0]).listRowInsets(EdgeInsets()) }
        }
    }

    @ViewBuilder private func picture(of element: Element) -> some View {
        if isOffline {
            Text(element.symbol)
                .font(.system(size: 72, weight: .medium))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.tile(ElementCategory(number: element.number)))
                .accessibilityHidden(true)
        } else {
            ElementPhoto(element: element)
        }
    }

    @ViewBuilder private func stepButton(_ offset: Int, _ icon: String) -> some View {
        if let neighbour = table.neighbour(of: elements[0], offset: offset) {
            Button { step(neighbour) } label: { Image(systemName: icon).frame(width: 20, height: 24) }
                .glassButton()
                .buttonBorderShape(.circle)
                .accessibilityLabel(neighbour.name)
        }
    }

    private var overview: some View {
        Section(label("overview")) {
            ForEach(elements) { NoteField(element: $0, isNamed: isComparing) }
            sideBySide { DescriptionText(element: $0) }
            row("english_name_colon") { $0.englishName }
            row("year_discovered", .year)
            row("discovered_by", .discoveredBy)
            row("group_label", .group)
            row("appearance", .appearance)
            row("element_electrons", .electrons)
            row("protons", .protons)
            row("neutrons", .neutrons)
        }
    }

    private var properties: some View {
        Section(label("properties")) {
            row("atomic_number") { String($0.number) }
            row("atomic_weight", .atomicMass)
            row("density", .density)
            row("electronegativity", .electronegativity)
            row("electronegativity_allen_colon", .electronegativityAllen)
            row("block", .block)
            if isOffline {
                row("emission_spectrum_colon") { _ in L("go_online_for_emission_lines") }
            } else {
                row(opening: { .emission($0) }) {
                    VStack(alignment: .leading) {
                        Text(label("emission_spectrum_colon"))
                        sideBySide { EmissionLines(symbol: $0.symbol).frame(height: 48) }
                    }
                }
            }
            row(opening: { .shells($0) }) {
                VStack(alignment: .leading) {
                    row("electron_shell_colon", .shells)
                    sideBySide { ShellDiagram(symbol: $0.symbol, shells: $0.shells).frame(height: 180) }
                }
            }
        }
    }

    private var temperatures: some View {
        Section(label("temperatures")) {
            row("boiling_point_kelvin") { $0.point(.boiling, in: .kelvin) }
            row("boiling_point_celsius") { $0.point(.boiling, in: .celsius) }
            row("boiling_point_fahrenheit") { $0.point(.boiling, in: .fahrenheit) }
            row("melting_point_kelvin") { $0.point(.melting, in: .kelvin) }
            row("melting_point_celsius") { $0.point(.melting, in: .celsius) }
            row("melting_point_fahrenheit") { $0.point(.melting, in: .fahrenheit) }
        }
    }

    private var atomic: some View {
        Section(label("atomic_properties")) {
            row("oxidation_states_colon") { element in
                let states = element.oxidationStates.map { $0 > 0 ? "+\($0)" : "\($0)" }
                return states.isEmpty ? nil : states.joined(separator: ", ")
            }
            row("electron_configuration_colon", .electronConfiguration)
            row("ion_charge_colon", .ionCharge)
            row(opening: { .ionization($0) }) { row("ionization_energies_colon") { $0.ionizationEnergies.first } }
                .disabled(elements[0].ionizationEnergies.isEmpty)
            row("atomic_radius_empirical_colon", .atomicRadiusEmpirical)
            row("atomic_radius_calculated_colon", .atomicRadius)
            row("covalent_radius_colon", .covalentRadius)
            row("van_der_waals_radius_colon", .vanDerWaalsRadius)
        }
    }

    private var electromagnetic: some View {
        Section(label("electromagnetic_properties")) {
            row("electrical_type", .electricalType)
            row("electrical_resistivity", .resistivity)
            row("work_function_colon", .workFunction)
            row("magnetic_type", .magneticType)
            row("curie_point_colon", .curiePoint, isPro: true)
            row("neel_point_colon", .neelPoint, isPro: true)
            // The data leaves this one's unit out.
            row("superconducting_point") { $0[.superconductingPoint].map { "\($0) K" } }
        }
    }

    private var thermodynamic: some View {
        Section(label("thermodynamic_properties")) {
            row("phase_stp", .phase)
            row("fusion_heat", .fusionHeat)
            row("specific_heat_capacity", .specificHeat)
            row("vaporization_heat", .vaporizationHeat)
            row("thermal_conductivity_colon", .thermalConductivity)
            row("thermal_expansion_colon", .thermalExpansion)
            row("molar_heat_capacity_colon", .molarHeatCapacity)
            row("molar_volume_colon", .molarVolume)
            row("electron_affinity_colon", .electronAffinity, isPro: true)
        }
    }

    private var nuclear: some View {
        Section(label("nuclear_properties")) {
            row("radioactive", .radioactive)
            row(opening: { .isotopes($0) }) { row("isotopes_title") { String($0.isotopes.count) } }
                .disabled(elements[0].isotopes.isEmpty)
            row("neutron_cross_sectional", .neutronCrossSection)
        }
    }

    private var hardness: some View {
        Section(label("hardness_properties")) {
            row("mohs_hardness", .mohs, isPro: true)
            row("vickers_hardness", .vickers, isPro: true)
            row("brinell_hardness", .brinell, isPro: true)
        }
    }

    private var additional: some View {
        Section(label("element_more_title")) {
            row("element_speed_sound", isPro: true) { speedOfSound(in: $0) }
            row("poissons_ratio", .poissonRatio, isPro: true)
            row("youngs_modulus", .youngModulus, isPro: true)
            row("bulk_modulus", .bulkModulus, isPro: true)
            row("shear_modulus", .shearModulus, isPro: true)
        }
    }

    /// One line per phase it was measured in, marked with the state symbols of chemical equations.
    private func speedOfSound(in element: Element) -> String? {
        let phases: [(mark: String, property: ElementProperty)] =
            [("(s)", .soundSolid), ("(l)", .soundLiquid), ("(g)", .soundGas)]
        let lines = phases.compactMap { phase in
            element[phase.property].map { "\(phase.mark) \(ElementFormat.superscripted($0))" }
        }
        return lines.isEmpty ? nil : lines.joined(separator: "\n")
    }

    private var abundance: some View {
        Section(label("abundance_title")) {
            ForEach(Abundance.allCases) { place in
                ValueRow(titleKey: place.titleKey, values: elements.map { place.text(for: $0) })
            }
        }
    }

    private var grid: some View {
        Section(label("grid_title")) {
            row("crystal_structure", .crystalStructure)
            row("grid_parameters") { $0.latticeConstants }
            row("debye_temperature_low_temperature_limit") { $0.debyeTemperature.low }
            row("debye_temperature_room_temperature") { $0.debyeTemperature.room }
            row("space_group_name_colon", .spaceGroupName, isPro: true)
            row("space_group_number_colon", .spaceGroupNumber, isPro: true)
            row("refractive_index_colon", .refractiveIndex, isPro: true)
        }
    }
}

/// The user's own note about an element. It goes with the account.
private struct NoteField: View {
    let title: String
    @AppStorage private var note: String
    @Environment(AccountStore.self) private var account
    @FocusState private var isWriting: Bool

    init(element: Element, isNamed: Bool) {
        title = isNamed ? "\(label("take_notes_for_element")) – \(element.name)" : label("take_notes_for_element")
        _note = AppStorage(wrappedValue: "", SettingsKey.note(element.key))
    }

    var body: some View {
        Label {
            // A Mac shows a title beside the field, and a prompt in it.
            TextField(title, text: $note, prompt: Text(title), axis: .vertical)
                .labelsHidden()
                .focused($isWriting)
                // Not when it is a sync that changes it.
                .onChange(of: note) { if isWriting { account.changed() } }
        } icon: {
            Icon("ic_edit").foregroundStyle(Color.accentColor)
        }
    }
}

/// The first lines of the description, and the rest on request.
private struct DescriptionText: View {
    let element: Element
    @State private var isWhole = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label("element_description_title"))
            Text(element[.description] ?? "---")
                .foregroundStyle(.secondary)
                .lineLimit(isWhole ? nil : 4)
            if !isWhole, element[.description] != nil {
                Button(L("read_more")) { isWhole = true }.buttonStyle(.borderless)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private extension Abundance {
    var titleKey: String {
        switch self {
        case .earthCrust: "abundance_earth_crust"
        case .earthSoils: "abundance_earth_soils"
        case .urbanSoils: "abundance_urban_soil"
        case .crustalRocks: "abundance_crustal_rocks"
        case .seaWater: "abundance_sea_water"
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
