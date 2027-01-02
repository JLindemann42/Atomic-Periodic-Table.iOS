import AtomicCore
import SwiftUI

struct MolarMassView: View {
    @State private var formula = ""

    var body: some View {
        WithElements { table in
            let result = ChemistryMath.parseFormula(formula) { table.element(symbol: $0)?.atomicMass }
            let saved = SavedItems(tool: .calculator) {
                let mass = Double($0.value).map { Number.decimals($0, 5) } ?? $0.value
                return SavedText(title: ElementFormat.formula($0.key), detail: "\(mass) g/mol", copy: "\($0.key) = \($0.value) g/mol")
            } restore: { formula = $0.key }
            ToolPage(tool: .calculator, current: result.map {
                // As many decimals as the other platforms write.
                SavedResult(key: formula, value: PlainNumber.text(($0.molarMass * 1e5).rounded() / 1e5))
            }) {
                VStack(alignment: .leading, spacing: 8) {
                    FormulaInput(title: label("calculator_formula"), prompt: "C6H12O6", text: $formula)
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(label("calc_molar_mass")).font(.subheadline.bold())
                        // The field itself can only show what is typed.
                        if result != nil { Text(verbatim: ElementFormat.formula(formula)).font(.subheadline) }
                    }
                    .padding(.horizontal, 4)
                    .padding(.top, 8)
                    ToolResult(result.map { Number.decimals($0.molarMass, 5) }, unit: "g/mol").padding(.horizontal, 4)
                }
                .toolHero()
            } side: {
                if let result {
                    let parts = result.parts.sorted { $0.percent > $1.percent }
                    VStack(alignment: .leading, spacing: 12) {
                        ToolHeading(L("calc_mass_share"))
                        ShareBar(parts: parts)
                        VStack(spacing: 0) {
                            ForEach(Array(parts.enumerated()), id: \.element.id) { index, part in
                                if index > 0 { Divider() }
                                ToolRow(
                                    tile: (part.symbol, index),
                                    name: table.element(symbol: part.symbol)?.name ?? part.symbol,
                                    detail: "\(Number.decimals(part.mass / Double(part.count), 5)) × \(part.count)",
                                    value: (part.percent / 100).formatted(.percent.precision(.fractionLength(0...2))),
                                    valueDetail: "\(Number.decimals(part.mass, 5)) g/mol"
                                )
                            }
                        }
                        .toolCard()
                    }
                }
                saved.rows
            }
        }
    }
}

/// How much of the mass each element is, as the parts of a bar.
private struct ShareBar: View {
    let parts: [CompositionPart]
    private static let gap: CGFloat = 3

    var body: some View {
        GeometryReader { space in
            let width = max(space.size.width - Self.gap * CGFloat(parts.count - 1), 0)
            HStack(spacing: Self.gap) {
                ForEach(Array(parts.enumerated()), id: \.element.id) { index, part in
                    let colour = Color.share(index)
                    Text(verbatim: part.percent >= 6 ? part.symbol : "")
                        .font(.callout.bold())
                        .minimumScaleFactor(0.5)
                        .foregroundStyle(colour.text)
                        .frame(width: width * part.percent / 100, height: space.size.height)
                        .background(colour.background)
                }
            }
        }
        .frame(height: 44)
        .clipShape(.rect(cornerRadius: 16))
        .accessibilityHidden(true)
    }
}
