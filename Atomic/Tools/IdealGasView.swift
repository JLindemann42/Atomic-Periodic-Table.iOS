import AtomicCore
import SwiftUI

/// PV = nRT for any one of the four.
struct IdealGasView: View {
    @State private var unknown = GasLaw.Quantity.pressure
    @State private var typed: [GasLaw.Quantity: String] = [:]
    @State private var units: [GasLaw.Quantity: GasUnit] = [:]

    var body: some View {
        Form {
            Section {
                Picker(label("ideal_gas_calculate_field"), selection: $unknown) {
                    ForEach(GasLaw.Quantity.allCases) { Text(label($0.titleKey)).tag($0) }
                }
                ForEach(GasLaw.Quantity.allCases.filter { $0 != unknown }) { quantity in
                    HStack {
                        TextField(label(quantity.titleKey), text: text(of: quantity))
                            .keyboardType(.numbersAndPunctuation)
                        unitPicker(quantity)
                    }
                }
            }
            Section(label("ideal_gas_result")) {
                HStack {
                    Text(result ?? "---").font(.title3.bold()).textSelection(.enabled)
                    Spacer()
                    unitPicker(unknown)
                    SaveButton(tool: .idealGas, current: current)
                }
            }
            SavedSection(tool: .idealGas, restore: restore)
        }
    }

    /// The fields of a saved item: the unknown, then each quantity's text and unit.
    private var current: SavedItem? {
        result.map { result in
            SavedItem(
                title: "\(label(unknown.titleKey)): \(result) \(unit(of: unknown).symbol)",
                fields: [unknown.rawValue] + GasLaw.Quantity.allCases.flatMap { [typed[$0] ?? "", unit(of: $0).symbol] }
            )
        }
    }

    private func restore(_ item: SavedItem) {
        let quantities = GasLaw.Quantity.allCases
        guard item.fields.count == 1 + 2 * quantities.count, let saved = GasLaw.Quantity(rawValue: item.fields[0])
        else { return }
        unknown = saved
        for (index, quantity) in quantities.enumerated() {
            typed[quantity] = item.fields[1 + 2 * index]
            units[quantity] = GasUnit.units(of: quantity).first { $0.symbol == item.fields[2 + 2 * index] }
        }
    }

    private var result: String? {
        func base(_ quantity: GasLaw.Quantity) -> Double? {
            quantity == unknown ? nil : Number.parse(typed[quantity] ?? "").map(unit(of: quantity).toBase)
        }
        guard let solved = GasLaw.solve(
            atm: base(.pressure), litres: base(.volume), moles: base(.moles), kelvin: base(.temperature)
        ) else { return nil }
        return Number.format(unit(of: solved.unknown).fromBase(solved.value))
    }

    private func unit(of quantity: GasLaw.Quantity) -> GasUnit { units[quantity] ?? GasUnit.units(of: quantity)[0] }

    private func text(of quantity: GasLaw.Quantity) -> Binding<String> {
        Binding { typed[quantity] ?? "" } set: { typed[quantity] = $0 }
    }

    private func unitPicker(_ quantity: GasLaw.Quantity) -> some View {
        Picker(label(quantity.titleKey), selection: Binding { unit(of: quantity) } set: { units[quantity] = $0 }) {
            ForEach(GasUnit.units(of: quantity)) { Text($0.symbol).tag($0) }
        }
        .labelsHidden()
        .fixedSize()
    }
}

private extension GasLaw.Quantity {
    var titleKey: String {
        switch self {
        case .pressure: "ideal_gas_pressure"
        case .volume: "ideal_gas_volume"
        case .moles: "ideal_gas_moles"
        case .temperature: "ideal_gas_temperature"
        }
    }
}
