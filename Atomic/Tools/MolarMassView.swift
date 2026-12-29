import AtomicCore
import SwiftUI

struct MolarMassView: View {
    @State private var formula = ""

    var body: some View {
        WithElements { table in
            let result = ChemistryMath.parseFormula(formula) { table.element(symbol: $0)?.atomicMass }
            Form {
                Section(label("calculator_card_title")) {
                    HStack {
                        TextField(label("calculator_formula"), text: $formula, prompt: Text(verbatim: "C6H12O6"))
                            .formulaField()
                        SaveButton(tool: .calculator, current: result.map {
                            // As many decimals as the other platforms write.
                            SavedResult(key: formula, value: PlainNumber.text(($0.molarMass * 1e5).rounded() / 1e5))
                        })
                    }
                    LabeledContent(
                        label("calc_molar_mass"), value: result.map { "\(Number.format($0.molarMass)) g/mol" } ?? "---"
                    )
                    .font(.headline)
                    if let result {
                        ForEach(result.parts) { part in
                            LabeledContent {
                                VStack(alignment: .trailing) {
                                    Text(verbatim: "\(Number.format(part.mass)) g/mol")
                                    Text((part.percent / 100).formatted(.percent.precision(.fractionLength(2))))
                                }
                            } label: {
                                Text(table.element(symbol: part.symbol)?.name ?? part.symbol)
                                Text(verbatim: "\(part.symbol) × \(part.count)")
                            }
                        }
                    } else {
                        Text(L("calc_elements_shown")).foregroundStyle(.secondary)
                    }
                }
                SavedSection(tool: .calculator, title: \.key) { formula = $0.key }
            }
        }
    }
}
