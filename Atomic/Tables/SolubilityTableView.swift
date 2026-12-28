import AtomicCore
import SwiftUI

/// Cations down, anions across.
struct SolubilityTableView: View {
    private let table = Reference.shared.solubility
    @State private var isHelpShown = false

    var body: some View {
        ScrollView([.horizontal, .vertical]) {
            Grid(horizontalSpacing: 2, verticalSpacing: 2) {
                GridRow {
                    Text(verbatim: "")
                    ForEach(table.anions, id: \.self) { ion($0) }
                }
                ForEach(table.rows, id: \.cation) { row in
                    GridRow {
                        ion(row.cation)
                        ForEach(Array(row.values.enumerated()), id: \.offset) { index, level in
                            cell(level, name: "\(row.cation) \(table.anions[index])")
                        }
                    }
                }
            }
            .padding()
        }
        .defaultScrollAnchor(.topLeading)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { isHelpShown = true } label: { Label(L("solubility_info_t"), image: "ic_info") }
            }
        }
        .sheet(isPresented: $isHelpShown) {
            GroupedList { Text(L("solubility_info_c")) }.panel(title: L("solubility_info_t"))
        }
    }

    private func ion(_ formula: String) -> some View {
        // Superscripts first: the charge's digits are then no longer plain digits.
        Text(ElementFormat.subscripted(formula: ElementFormat.superscripted(formula)))
            .font(.callout.bold())
            .frame(minWidth: 64, minHeight: 40)
    }

    private func cell(_ level: Reference.Solubility.Level, name: String) -> some View {
        Text(level.rawValue)
            .frame(minWidth: 64, minHeight: 40)
            .background(colour(of: level).opacity(0.3), in: .rect(cornerRadius: 6))
            .accessibilityLabel("\(name): \(level.rawValue)")
    }

    private func colour(of level: Reference.Solubility.Level) -> Color {
        switch level {
        case .soluble: .green
        case .slightly: .yellow
        case .insoluble: .red
        case .none: .gray
        }
    }
}
