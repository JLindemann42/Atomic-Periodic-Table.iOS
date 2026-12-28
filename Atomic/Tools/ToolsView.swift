import SwiftUI

enum Tool: String, DirectoryItem {
    case calculator, units, balancer, idealGas, dictionary

    static let directory = "tools"

    var id: String { rawValue }
    var isPro: Bool { false }
    var route: Route { .tool(self) }

    var entry: DirectoryEntry {
        switch self {
        case .calculator: DirectoryEntry("calculator_title", "calculator_text", "cal", "scalemass")
        case .units: DirectoryEntry("unit_title", "unit_description", "uni", "ruler")
        case .balancer: DirectoryEntry("balancer_tool_title", "balancer_tool_text", "bal", "equal.circle")
        case .idealGas: DirectoryEntry("ideal_gas_calculator_title", "ideal_gas_text", "gas", "gauge.with.dots.needle.50percent")
        case .dictionary: DirectoryEntry("dictionary", "dictionary_text", "dic", "character.book.closed")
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
        .navigationBarTitleDisplayMode(self == .dictionary ? .inline : .large)
        .countingUse(of: self)
    }
}

struct ToolsView: View {
    var body: some View { DirectoryList<Tool>() }
}

extension View {
    /// For a formula: capitals mean something in one, so the keyboard must leave them alone.
    func formulaField() -> some View {
        textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.asciiCapable)
    }
}
