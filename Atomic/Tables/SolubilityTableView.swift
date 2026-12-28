import AtomicCore
import SwiftUI

/// Cations down, anions across.
struct SolubilityTableView: View {
    private let table = Reference.shared.solubility

    var body: some View {
        ScrollView([.horizontal, .vertical]) {
            VStack(alignment: .leading, spacing: 12) {
                Text(L("solubility_info_c")).font(.caption).foregroundStyle(.secondary)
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
            }
            .padding()
        }
        .defaultScrollAnchor(.topLeading)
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
