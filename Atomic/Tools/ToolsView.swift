import SwiftUI

enum Tool: String, DirectoryItem {
    case calculator, units, balancer, idealGas, dictionary

    static let directory = "tools"

    var id: String { rawValue }
    var isPro: Bool { false }
    var route: Route { .tool(self) }

    var usage: Usage? {
        switch self {
        case .calculator, .idealGas: .calculations
        case .dictionary: .dictionary
        case .units, .balancer: nil
        }
    }

    var entry: DirectoryEntry {
        switch self {
        case .calculator: DirectoryEntry("calculator_title", "calculator_text", "cal", "ic_calculator")
        case .units: DirectoryEntry("unit_title", "unit_description", "uni", "ic_unit")
        case .balancer: DirectoryEntry("balancer_tool_title", "balancer_tool_text", "bal", "ic_sync")
        case .idealGas: DirectoryEntry("ideal_gas_calculator_title", "ideal_gas_text", "gas", "ic_vaporization")
        case .dictionary: DirectoryEntry("dictionary", "dictionary_text", "dic", "ic_dictionary")
        }
    }

    @MainActor @ViewBuilder var screen: some View {
        Group {
            switch self {
            case .calculator: MolarMassView().textPage()
            case .units: UnitConverterView().textPage()
            case .balancer: BalancerView().textPage()
            case .idealGas: IdealGasView().textPage()
            case .dictionary: DictionaryView()
            }
        }
        .navigationTitle(label(entry.titleKey))
        .modifier(ToolTitle(isSmall: self == .dictionary))
        .countingUse(of: self)
    }
}

#if os(iOS)
struct ToolsView: View {
    var body: some View { DirectoryList<Tool>() }
}
#endif

/// Large on a phone. On a wide page the tool is in the middle, and so is its title.
private struct ToolTitle: ViewModifier {
    let isSmall: Bool
    @Environment(\.pageWidth) private var width

    func body(content: Content) -> some View {
        content.navigationBarTitleDisplayMode(isSmall || width.hasTwoParts ? .inline : .large)
    }
}

extension View {
    /// For a formula: capitals mean something in one, so the keyboard must leave them alone.
    func formulaField() -> some View {
        textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.asciiCapable)
    }
}
