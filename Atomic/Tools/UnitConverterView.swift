import AtomicCore
import SwiftUI

struct UnitConverterView: View {
    @State private var category = UnitCatalog.categories[0]
    @State private var from = UnitCatalog.categories[0].units[0]
    @State private var to = UnitCatalog.categories[0].units[1]
    @State private var typed = "1"

    private var result: String? {
        Number.parse(typed).map { Number.format(UnitCatalog.convert($0, from: from, to: to, in: category)) }
    }

    private var formula: String {
        if category == UnitCatalog.temperature { return UnitCatalog.temperatureFormula(from: from, to: to) }
        return "1 \(from.name) = \(Number.format(UnitCatalog.convert(1, from: from, to: to, in: category))) \(to.name)"
    }

    private var current: SavedItem? {
        result.map {
            SavedItem(title: "\(typed) \(from.name) = \($0) \(to.name)", fields: [category.name, from.name, to.name, typed])
        }
    }

    var body: some View {
        Form {
            Section(label("unit_category")) {
                // Set here and not in onChange, which would also undo the units of a restored favourite.
                Picker(label("unit_category"), selection: Binding { category } set: { chosen in
                    category = chosen
                    from = chosen.units[0]
                    to = chosen.units[1]
                }) {
                    ForEach(UnitCatalog.categories) { Text($0.name).tag($0) }
                }
                HStack {
                    TextField(label("unit_enter_value"), text: $typed).keyboardType(.numbersAndPunctuation)
                    picker(label("unit_enter_value"), $from)
                }
                HStack {
                    Text(result ?? "---").font(.title3.bold()).textSelection(.enabled)
                    Spacer()
                    picker(label("unit_output_value"), $to)
                }
                HStack {
                    Text(formula).foregroundStyle(.secondary)
                    Spacer()
                    SaveButton(tool: .units, current: current)
                }
            }
            SavedSection(tool: .units, restore: restore)
        }
    }

    private func restore(_ item: SavedItem) {
        guard item.fields.count == 4,
              let category = UnitCatalog.categories.first(where: { $0.name == item.fields[0] }),
              let from = category.units.first(where: { $0.name == item.fields[1] }),
              let to = category.units.first(where: { $0.name == item.fields[2] }) else { return }
        self.category = category
        self.from = from
        self.to = to
        typed = item.fields[3]
    }

    private func picker(_ title: String, _ unit: Binding<UnitCatalog.Unit>) -> some View {
        Picker(title, selection: unit) {
            ForEach(category.units) { Text($0.name).tag($0) }
        }
        .labelsHidden()
        .fixedSize()
    }
}
