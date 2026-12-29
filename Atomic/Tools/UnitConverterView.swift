import AtomicCore
import SwiftUI

struct UnitConverterView: View {
    @State private var category = UnitCatalog.categories[0]
    @State private var from = UnitCatalog.categories[0].units[0]
    @State private var to = UnitCatalog.categories[0].units[1]
    @State private var typed = "1"

    private var converted: Double? { Number.parse(typed).map { UnitCatalog.convert($0, from: from, to: to, in: category) } }

    private var result: String? { converted.map(Number.format) }

    private var formula: String {
        if category == UnitCatalog.temperature { return UnitCatalog.temperatureFormula(from: from, to: to) }
        return "1 \(from.name) = \(Number.format(UnitCatalog.convert(1, from: from, to: to, in: category))) \(to.name)"
    }

    private var current: SavedResult? {
        guard let input = Number.parse(typed), let converted else { return nil }
        let conversion = UnitConversion(category: category.name, from: from.name, to: to.name, input: input)
        return SavedResult(key: conversion.key, value: PlainNumber.rounded(converted))
    }

    private func title(of result: SavedResult) -> String {
        guard let saved = UnitConversion(key: result.key), let converted = Double(result.value) else { return result.value }
        return "\(Number.format(saved.input)) \(saved.from) = \(Number.format(converted)) \(saved.to)"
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
            SavedSection(tool: .units, title: title, restore: restore)
        }
    }

    private func restore(_ result: SavedResult) {
        guard let saved = UnitConversion(key: result.key),
              let category = UnitCatalog.categories.first(where: { $0.name == saved.category }),
              let from = category.units.first(where: { $0.name == saved.from }),
              let to = category.units.first(where: { $0.name == saved.to }) else { return }
        self.category = category
        self.from = from
        self.to = to
        typed = PlainNumber.text(saved.input)
    }

    private func picker(_ title: String, _ unit: Binding<UnitCatalog.Unit>) -> some View {
        Picker(title, selection: unit) {
            ForEach(category.units) { Text($0.name).tag($0) }
        }
        .labelsHidden()
        .fixedSize()
    }
}
