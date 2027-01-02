import AtomicCore
import SwiftUI

/// PV = nRT for any one of the four.
struct IdealGasView: View {
    @State private var unknown = GasLaw.Quantity.pressure
    @State private var typed: [GasLaw.Quantity: String] = [:]
    @State private var units: [GasLaw.Quantity: GasUnit] = [:]

    var body: some View {
        let saved = SavedItems(tool: .idealGas) {
            SavedText(title: $0.value, detail: $0.key, copy: "\($0.value) (\($0.key))")
        } restore: { restore($0) }
        ToolPage(tool: .idealGas, current: current) {
            ToolHeading(label("ideal_gas_calculate_field"))
            HStack(spacing: 8) { ForEach(GasLaw.Quantity.allCases, content: choice) }
            VStack(alignment: .leading, spacing: 4) {
                Text(unknown.name).font(.subheadline.bold())
                HStack {
                    ToolResult(solved.map(Number.format))
                    unitPill(unknown)
                }
            }
            .toolHero()
            ForEach(GasLaw.Quantity.allCases.filter { $0 != unknown }) { quantity in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(quantity.name).font(.subheadline).foregroundStyle(.secondary).accessibilityHidden(true)
                        NumberInput(quantity.name, text: text(of: quantity), size: 26)
                    }
                    unitPill(quantity)
                }
                .padding(.vertical, 4)
                .toolCard()
            }
        } side: {
            saved.rows
        }
    }

    private func choice(_ quantity: GasLaw.Quantity) -> some View {
        let isChosen = quantity == unknown
        return Button { unknown = quantity } label: {
            VStack(spacing: 0) {
                Text(verbatim: quantity.symbol).font(.title2.bold())
                Text(quantity.name).font(.caption.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.6)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity)
            .foregroundStyle(isChosen ? Color.onAccent : Color.primary)
            .background(isChosen ? Color.accentColor : Color(platform: .cardBackground), in: .rect(cornerRadius: 20))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(quantity.name)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    private var current: SavedResult? {
        solved.map { solved in
            let known = GasLaw.Quantity.allCases.filter { $0 != unknown }.map {
                // With a point, because in "22,4" the comma would be read as the end.
                GasSummary.Known(
                    quantity: $0, value: Number.parse(typed[$0] ?? "").map(PlainNumber.text) ?? "", unit: unit(of: $0).symbol
                )
            }
            return SavedResult(
                key: GasSummary(known: known).key, value: "\(PlainNumber.rounded(solved)) \(unit(of: unknown).symbol)"
            )
        }
    }

    private func restore(_ result: SavedResult) {
        let summary = GasSummary(key: result.key)
        guard let missing = summary.unknown else { return }
        func unit(_ symbol: String, of quantity: GasLaw.Quantity) -> GasUnit? {
            GasUnit.units(of: quantity).first { $0.symbol == symbol }
        }
        unknown = missing
        typed[missing] = nil
        units[missing] = result.value.split(separator: " ").last.flatMap { unit(String($0), of: missing) }
        for known in summary.known {
            typed[known.quantity] = known.value
            units[known.quantity] = unit(known.unit, of: known.quantity)
        }
    }

    /// In the unit that is chosen for it.
    private var solved: Double? {
        func base(_ quantity: GasLaw.Quantity) -> Double? {
            quantity == unknown ? nil : Number.parse(typed[quantity] ?? "").map(unit(of: quantity).toBase)
        }
        guard let solved = GasLaw.solve(
            atm: base(.pressure), litres: base(.volume), moles: base(.moles), kelvin: base(.temperature)
        ) else { return nil }
        return unit(of: solved.unknown).fromBase(solved.value)
    }

    private func unit(of quantity: GasLaw.Quantity) -> GasUnit { units[quantity] ?? GasUnit.units(of: quantity)[0] }

    private func text(of quantity: GasLaw.Quantity) -> Binding<String> {
        Binding { typed[quantity] ?? "" } set: { typed[quantity] = $0 }
    }

    private func unitPill(_ quantity: GasLaw.Quantity) -> some View {
        UnitPill(
            title: quantity.name, units: GasUnit.units(of: quantity),
            selection: Binding { unit(of: quantity) } set: { units[quantity] = $0 }
        ) { $0.symbol }
    }
}

private extension GasLaw.Quantity {
    var symbol: String {
        switch self {
        case .pressure: "P"
        case .volume: "V"
        case .moles: "n"
        case .temperature: "T"
        }
    }

    /// "Pressure": Android's texts say "Pressure (P):".
    var name: String {
        label(titleKey).replacingOccurrences(of: #"\s*[(（][^)）]*[)）]"#, with: "", options: .regularExpression)
    }

    private var titleKey: String {
        switch self {
        case .pressure: "ideal_gas_pressure"
        case .volume: "ideal_gas_volume"
        case .moles: "ideal_gas_moles"
        case .temperature: "ideal_gas_temperature"
        }
    }
}
