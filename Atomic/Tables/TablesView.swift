import SwiftUI

/// The reference tables, in the order they are listed.
enum ReferenceTable: String, CaseIterable, Identifiable {
    case isotopes, indicators, electrochemical, equations, ionization, solubility, poisson, constants, geology, alloys

    var id: String { rawValue }

    var isPro: Bool {
        switch self {
        case .poisson, .constants, .geology, .alloys: true
        default: false
        }
    }

    var entry: DirectoryEntry {
        switch self {
        case .isotopes: DirectoryEntry("isotopes_title", "isotopes_table_description", "atom")
        case .indicators: DirectoryEntry("table_ph", "table_ph_text", "eyedropper")
        case .electrochemical: DirectoryEntry("table_electrochemical", "table_electrochemical_text", "bolt")
        case .equations: DirectoryEntry("table_equations", "table_equations_text", "function")
        case .ionization: DirectoryEntry("table_ionization", "table_ionization_text", "plus.circle")
        case .solubility: DirectoryEntry("table_solubility", "table_solubility_text", "drop")
        case .poisson: DirectoryEntry("table_poisson", "table_poisson_text", "arrow.up.and.down.and.arrow.left.and.right")
        case .constants: DirectoryEntry("constants_tite", "table_constants_text", "number")
        case .geology: DirectoryEntry("table_geology", "table_geology_text", "mountain.2")
        case .alloys: DirectoryEntry("table_alloy", "table_alloy_text", "square.stack.3d.up")
        }
    }

    @MainActor @ViewBuilder var screen: some View {
        ProGate(isPro: isPro) {
            switch self {
            case .isotopes: IsotopeTableView()
            case .indicators: IndicatorTableView()
            case .electrochemical: ElectrochemicalTableView()
            case .equations: EquationTableView()
            case .ionization: IonizationTableView()
            case .solubility: SolubilityTableView()
            case .poisson: PoissonTableView()
            case .constants: ConstantTableView()
            case .geology: GeologyTableView()
            case .alloys: AlloyTableView()
            }
        }
        .navigationTitle(label(entry.titleKey))
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct TablesView: View {
    var body: some View {
        List(ReferenceTable.allCases) { table in
            DirectoryRow(entry: table.entry, isPro: table.isPro, route: .table(table))
        }
        .navigationTitle(L("Tables"))
    }
}
