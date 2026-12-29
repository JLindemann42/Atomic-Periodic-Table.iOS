import AtomicCore
import SwiftUI

struct BalancerView: View {
    @State private var equation = ""
    @Environment(AppModel.self) private var model

    private static let examples = [
        "Fe + O2 -> Fe2O3", "C3H8 + O2 -> CO2 + H2O", "Al + HCl -> AlCl3 + H2",
        "KMnO4 + HCl -> KCl + MnCl2 + H2O + Cl2",
    ]

    private enum Outcome {
        case balanced(EquationBalancer.Balanced)
        case message(String)
    }

    var body: some View {
        WithElements { table in
            Form {
                Section(label("balancer_tool_card_title")) {
                    HStack {
                        TextField(L("balancer_tool_hint"), text: $equation).formulaField()
                        SaveButton(tool: .balancer, current: current(table))
                    }
                }
                switch outcome(table) {
                case .balanced(let balanced):
                    Section(label("balancer_tool_result")) {
                        Text(text(of: balanced)).font(.title3.bold()).textSelection(.enabled)
                    }
                    Section(label("ai_equation_check_header")) {
                        ForEach(balanced.tally) { Text(text(of: $0)) }
                    }
                case .message(let message):
                    Section { Text(message).foregroundStyle(.secondary) }
                }
                SavedSection(tool: .balancer) { ElementFormat.subscripted(formula: $0.value) } restore: { equation = $0.key }
                Section {
                    ForEach(Self.examples, id: \.self) { example in Button(example) { equation = example } }
                } header: {
                    Text(label("balancer_tool_examples"))
                } footer: {
                    Text(L("balancer_tool_note"))
                }
            }
        }
        // What the chat has just balanced, also when this screen is the one it is over.
        .onChange(of: model.equation, initial: true) {
            guard let asked = model.equation else { return }
            equation = asked
            model.equation = nil
        }
    }

    private func current(_ table: ElementTable) -> SavedResult? {
        guard case .balanced(let balanced) = outcome(table) else { return nil }
        // "4Fe + 3O2 → 2Fe2O3", as the other platforms write it.
        func side(_ terms: [EquationBalancer.Term]) -> String {
            terms.map { $0.coefficient == 1 ? $0.formula : "\($0.coefficient)\($0.formula)" }.joined(separator: " + ")
        }
        return SavedResult(key: equation, value: "\(side(balanced.reactants)) → \(side(balanced.products))")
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

    private func text(of balanced: EquationBalancer.Balanced) -> String {
        func side(_ terms: [EquationBalancer.Term]) -> String {
            terms.map { term in
                let formula = ElementFormat.subscripted(formula: term.formula)
                return term.coefficient == 1 ? formula : "\(term.coefficient) \(formula)"
            }.joined(separator: " + ")
        }
        return "\(side(balanced.reactants)) → \(side(balanced.products))"
    }

    private func text(of tally: EquationBalancer.Tally) -> String {
        plain(String(format: L("ai_equation_tally_row"), tally.symbol, tally.left, tally.right))
    }

    /// These texts are written for Android's chat, with its bold marks.
    private func plain(_ text: String) -> String { text.replacingOccurrences(of: "**", with: "") }
}
