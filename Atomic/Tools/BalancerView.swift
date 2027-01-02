import AtomicCore
import SwiftUI

struct BalancerView: View {
    @State private var equation = ""
    @Environment(AppModel.self) private var model

    private static let examples = [
        "Fe + O2 -> Fe2O3", "C3H8 + O2 -> CO2 + H2O", "KMnO4 + HCl -> KCl + MnCl2 + H2O + Cl2",
    ]

    private enum Outcome {
        case balanced(EquationBalancer.Balanced)
        case message(String)
    }

    var body: some View {
        WithElements { table in
            let found = outcome(table)
            let saved = SavedItems(tool: .balancer) {
                SavedText(title: ElementFormat.subscripted(formula: $0.value), detail: printed($0.key), copy: $0.value)
            } restore: { equation = $0.key }
            ToolPage(tool: .balancer, current: current(found)) {
                VStack(alignment: .leading, spacing: 8) {
                    FormulaInput(title: label("balancer_tool_card_title"), prompt: L("balancer_tool_hint"), text: $equation)
                    Text(label("balancer_tool_result")).font(.subheadline.bold()).padding(.horizontal, 4).padding(.top, 8)
                    Group {
                        switch found {
                        case .balanced(let balanced):
                            Text(ElementFormat.subscripted(formula: written(balanced))).font(.title.bold()).textSelection(.enabled)
                        case .message(let message): Text(message)
                        }
                    }
                    .padding(.horizontal, 4)
                    .padding(.bottom, 4)
                }
                .toolHero()
                ToolHeading(label("balancer_tool_examples")).padding(.top, 8)
                FlowLayout {
                    ForEach(Self.examples, id: \.self) { example in
                        Button { equation = example } label: { Text(printed(example)).toolCapsule() }.buttonStyle(.plain)
                    }
                }
                Text(L("balancer_tool_note")).font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 8)
            } side: {
                if case .balanced(let balanced) = found {
                    VStack(alignment: .leading, spacing: 12) {
                        ToolHeading(label("ai_equation_check_header"))
                        VStack(spacing: 0) {
                            ForEach(Array(balanced.tally.enumerated()), id: \.element.id) { index, atoms in
                                if index > 0 { Divider() }
                                ToolRow(
                                    tile: (atoms.symbol, index), name: table.element(symbol: atoms.symbol)?.name ?? atoms.symbol,
                                    value: "\(atoms.left) = \(atoms.right)"
                                )
                            }
                        }
                        .toolCard()
                    }
                }
                saved.rows
            }
        }
        // What the chat has just balanced, also when this screen is the one it is over.
        .onChange(of: model.equation, initial: true) {
            guard let asked = model.equation else { return }
            equation = asked
            model.equation = nil
        }
    }

    private func current(_ outcome: Outcome) -> SavedResult? {
        guard case .balanced(let balanced) = outcome else { return nil }
        return SavedResult(key: equation, value: written(balanced))
    }

    /// "4Fe + 3O2 → 2Fe2O3", as the other platforms write it.
    private func written(_ balanced: EquationBalancer.Balanced) -> String {
        func side(_ terms: [EquationBalancer.Term]) -> String {
            terms.map { $0.coefficient == 1 ? $0.formula : "\($0.coefficient)\($0.formula)" }.joined(separator: " + ")
        }
        return "\(side(balanced.reactants)) → \(side(balanced.products))"
    }

    private func printed(_ equation: String) -> String {
        ElementFormat.formula(equation.replacingOccurrences(of: "->", with: "→"))
    }

    private func outcome(_ table: ElementTable) -> Outcome {
        switch EquationBalancer.parse(equation, isKnown: { table.element(symbol: $0) != nil }) {
        case .noArrow: .message(L("balancer_tool_prompt"))
        case .notAnEquation: .message(L("ai_equation_parse_failed"))
        case .tooManySpecies: .message(L("ai_equation_too_large"))
        case .sides(let reactants, let products):
            switch EquationBalancer.balance(reactants: reactants, products: products) {
            case .success(let balanced): .balanced(balanced)
            case .failure(.oneSidedElement(let symbol)):
                .message(plain(String(format: L("ai_equation_one_sided_named"), symbol)))
            case .failure(.noSolution): .message(L("ai_equation_no_solution"))
            case .failure(.underdetermined): .message(L("ai_equation_underdetermined"))
            case .failure(.tooLarge): .message(L("ai_equation_too_large"))
            }
        }
    }

    /// These texts are written for Android's chat, with its bold marks.
    private func plain(_ text: String) -> String { text.replacingOccurrences(of: "**", with: "") }
}
