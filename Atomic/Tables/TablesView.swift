import SwiftUI

/// The reference tables, in the order they are listed.
enum ReferenceTable: String, DirectoryItem {
    case isotopes, indicators, electrochemical, equations, ionization, solubility, poisson, nuclides, constants, geology
    case emission, alloys

    static let directory = "tables"

    var id: String { rawValue }
    var route: Route { .table(self) }
    var usage: Usage? { .tables }

    var isPro: Bool {
        switch self {
        case .poisson, .nuclides, .constants, .geology, .emission, .alloys: true
        default: false
        }
    }

    var entry: DirectoryEntry {
        switch self {
        case .isotopes: DirectoryEntry("isotopes_title", "isotopes_table_description", "iso", "ic_isotopes")
        case .indicators: DirectoryEntry("table_ph", "table_ph_text", "phi", "ic_chemistry")
        case .electrochemical: DirectoryEntry("table_electrochemical", "table_electrochemical_text", "ele", "ic_sort")
        case .equations: DirectoryEntry("table_equations", "table_equations_text", "eqe", "ic_math")
        case .ionization: DirectoryEntry("table_ionization", "table_ionization_text", "ion", "ic_stats")
        case .solubility: DirectoryEntry("table_solubility", "table_solubility_text", "sol", "ic_simple")
        case .poisson: DirectoryEntry("table_poisson", "table_poisson_text", "poi", "ic_hardness")
        case .nuclides: DirectoryEntry("table_nuclide", "table_nuclide_text", "nuc", "ic_nucleari")
        case .constants: DirectoryEntry("constants_tite", "table_constants_text", "con", "ic_physics")
        case .geology: DirectoryEntry("table_geology", "table_geology_text", "geo", "ic_earth")
        case .emission: DirectoryEntry("emission_title", "emission_text", "emi", "ic_temp_icon")
        case .alloys: DirectoryEntry("table_alloy", "table_alloy_text", "alo", "ic_weight_outline")
        }
    }

    @MainActor @ViewBuilder var screen: some View {
        ProGate(isPro: isPro) {
            switch self {
            case .isotopes: IsotopeTableView()
            case .indicators: IndicatorTableView().textPage()
            case .electrochemical: ElectrochemicalTableView()
            case .equations: EquationTableView()
            case .ionization: IonizationTableView()
            case .solubility: SolubilityTableView()
            case .poisson: PoissonTableView()
            case .nuclides: NuclideTableView()
            case .constants: ConstantTableView()
            case .geology: GeologyTableView()
            case .emission: EmissionTableView()
            case .alloys: AlloyTableView()
            }
        }
        .navigationTitle(label(entry.titleKey))
        .navigationBarTitleDisplayMode(.inline)
        .countingUse(of: self)
    }
}

#if os(iOS)
struct TablesView: View {
    var body: some View { DirectoryList<ReferenceTable>() }
}
#endif
