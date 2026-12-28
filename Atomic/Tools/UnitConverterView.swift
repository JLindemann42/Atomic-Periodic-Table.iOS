import AtomicCore
import SwiftUI

struct UnitConverterView: View {
    @State private var category = UnitCatalog.categories[0]
    @State private var from = UnitCatalog.categories[0].units[0]
    @State private var to = UnitCatalog.categories[0].units[1]
    @State private var typed = "1"

    private var result: String {
        Number.parse(typed).map { Number.format(UnitCatalog.convert($0, from: from, to: to, in: category)) } ?? "---"
    }

    var body: some View {
        Form {
            Picker(label("unit_category"), selection: $category) {
                ForEach(UnitCatalog.categories) { Text($0.name).tag($0) }
            }
            Section(label("unit_enter_value")) {
                TextField("1", text: $typed).keyboardType(.numbersAndPunctuation)
                picker(label("unit_enter_value"), $from)
            }
            Section(label("unit_output_value")) {
                Text(result).font(.title3.bold()).textSelection(.enabled)
                picker(label("unit_output_value"), $to)
            }
            Button { (from, to) = (to, from) } label: {
                Label("\(to.name) → \(from.name)", systemImage: "arrow.up.arrow.down")
            }
        }
        .onChange(of: category) { _, category in
            from = category.units[0]
            to = category.units[1]
        }
    }

    private func picker(_ title: String, _ unit: Binding<UnitCatalog.Unit>) -> some View {
        Picker(title, selection: unit) {
            ForEach(category.units) { Text($0.name).tag($0) }
        }
        .labelsHidden()
    }
}
