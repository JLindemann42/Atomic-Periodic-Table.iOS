import AtomicCore
import SwiftUI

/// PV = nRT for any one of the four.
struct IdealGasView: View {
    @State private var unknown = GasLaw.Quantity.pressure
    @State private var typed: [GasLaw.Quantity: String] = [:]
    @State private var units: [GasLaw.Quantity: GasUnit] = [:]

    var body: some View {
        Form {
            Picker(label("ideal_gas_calculate_field"), selection: $unknown) {
                ForEach(GasLaw.Quantity.allCases) { Text(label($0.titleKey)).tag($0) }
            }
            Section {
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
                    Text(result).font(.title3.bold()).textSelection(.enabled)
                    Spacer()
                    unitPicker(unknown)
                }
            }
        }
    }

    private var result: String {
        func base(_ quantity: GasLaw.Quantity) -> Double? {
            quantity == unknown ? nil : Number.parse(typed[quantity] ?? "").map(unit(of: quantity).toBase)
        }
        guard let solved = GasLaw.solve(
            atm: base(.pressure), litres: base(.volume), moles: base(.moles), kelvin: base(.temperature)
        ) else { return "---" }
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
