import SwiftUI

enum Tool: String, CaseIterable, Identifiable {
    case calculator, units, balancer, idealGas, dictionary

    var id: String { rawValue }

    var entry: DirectoryEntry {
        switch self {
        case .calculator: DirectoryEntry("calculator_title", "calculator_text", "scalemass")
        case .units: DirectoryEntry("unit_title", "unit_description", "ruler")
        case .balancer: DirectoryEntry("balancer_tool_title", "balancer_tool_text", "equal.circle")
        case .idealGas: DirectoryEntry("ideal_gas_calculator_title", "ideal_gas_text", "gauge.with.dots.needle.50percent")
        case .dictionary: DirectoryEntry("dictionary", "dictionary_text", "character.book.closed")
        }
    }

    @MainActor @ViewBuilder var screen: some View {
        Group {
            switch self {
            case .calculator: MolarMassView()
            case .units: UnitConverterView()
            case .balancer: BalancerView()
            case .idealGas: IdealGasView()
            case .dictionary: DictionaryView()
            }
        }
        .navigationTitle(label(entry.titleKey))
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct ToolsView: View {
    var body: some View {
        List(Tool.allCases) { tool in
            DirectoryRow(entry: tool.entry, isPro: false, route: .tool(tool))
        }
        .navigationTitle(L("tools"))
    }
}

extension View {
    /// For a formula: capitals mean something in one, so the keyboard must leave them alone.
    func formulaField() -> some View {
        textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.asciiCapable)
    }
}
