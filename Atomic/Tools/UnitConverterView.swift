import AtomicCore
import SwiftUI

/// Converts a number from one unit to another, and shows it in every other unit of the category.
struct UnitConverterView: View {
    @State private var category = UnitCatalog.categories[0]
    @State private var from = UnitCatalog.categories[0].units[0]
    @State private var to = UnitCatalog.categories[0].units[1]
    @State private var typed = "1"

    private func converted(to unit: UnitCatalog.Unit) -> Double? {
        Number.parse(typed).map { UnitCatalog.convert($0, from: from, to: unit, in: category) }
    }

    private var formula: String {
        if category == UnitCatalog.temperature, from != to { return UnitCatalog.temperatureFormula(from: from, to: to) }
        let one = UnitCatalog.convert(1, from: from, to: to, in: category)
        return "1 \(UnitNames.unit(from.name)) = \(Number.format(one)) \(UnitNames.unit(to.name))"
    }

    private var current: SavedResult? {
        guard let input = Number.parse(typed), let value = converted(to: to) else { return nil }
        let conversion = UnitConversion(category: category.name, from: from.name, to: to.name, input: input)
        return SavedResult(key: conversion.key, value: PlainNumber.rounded(value))
    }

    private func text(of result: SavedResult) -> SavedText {
        guard let saved = UnitConversion(key: result.key), let converted = Double(result.value) else {
            return SavedText(title: result.value, copy: result.value)
        }
        let given = "\(Number.format(saved.input)) \(UnitNames.unit(saved.from))"
        let unit = UnitNames.unit(saved.to)
        return SavedText(title: "\(given) → \(unit)", copy: "\(given) = \(Number.format(converted)) \(unit)")
    }

    var body: some View {
        let saved = SavedItems(tool: .units, text: text, restore: restore)
        ToolPage(tool: .units, current: current) {
            categories
            VStack(spacing: 6) {
                panel(.init(topLeading: 28, bottomLeading: 12, bottomTrailing: 12, topTrailing: 28), Color(platform: .cardBackground)) {
                    pill($from)
                    NumberInput(label("unit_enter_value"), text: $typed, size: 44).padding(.trailing, 72)
                }
                panel(.init(topLeading: 12, bottomLeading: 28, bottomTrailing: 28, topTrailing: 12), .toolHero) {
                    pill($to)
                    ToolResult(converted(to: to).map(Number.format), size: 44).foregroundStyle(Color.onToolHero)
                }
            }
            .overlay(alignment: .trailing) { swapButton }
            Text(formula).font(.subheadline).foregroundStyle(.secondary).padding(.horizontal, 8)
            saved.chips
        } side: {
            VStack(alignment: .leading, spacing: 12) {
                ToolHeading(L("unit_every"))
                everyUnit
            }
            saved.note
        }
    }

    private var categories: some View {
        ScrollViewReader { reader in
            ScrollView(.horizontal) {
                GlassGroup {
                    HStack(spacing: 8) {
                        ForEach(UnitCatalog.categories) { each in
                            let isChosen = each == category
                            Button { choose(each) } label: {
                                if isChosen {
                                    Text(UnitNames.category(each.name))
                                        .font(.subheadline.weight(.semibold))
                                        .padding(.horizontal, 16)
                                        .frame(minHeight: 40)
                                        .foregroundStyle(Color.onAccent)
                                        .background(Color.accentColor, in: .capsule)
                                } else {
                                    Text(UnitNames.category(each.name)).toolCapsule()
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(isChosen ? .isSelected : [])
                            .id(each.id)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
            .onChange(of: category) { withAnimation { reader.scrollTo(category.id, anchor: .center) } }
        }
    }

    private func panel<Content: View>(
        _ corners: RectangleCornerRadii, _ colour: Color, @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 8, content: content)
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 122, alignment: .leading)
            .background(colour, in: UnevenRoundedRectangle(cornerRadii: corners))
    }

    private func pill(_ unit: Binding<UnitCatalog.Unit>) -> some View {
        UnitPill(title: label("unit_category"), units: category.units, selection: unit) { UnitNames.unit($0.name) }
    }

    private var swapButton: some View {
        Button { (from, to) = (to, from) } label: {
            Image(systemName: "arrow.up.arrow.down").font(.title3.bold()).frame(width: 36, height: 36)
        }
        .glassButton(isProminent: true)
        .buttonBorderShape(.circle)
        .background { Circle().fill(Color(platform: .pageBackground)).padding(-4) }
        .accessibilityLabel(L("unit_swap"))
        .padding(.trailing, 20)
    }

    private var everyUnit: some View {
        VStack(spacing: 0) {
            ForEach(category.units.filter { $0 != from }) { unit in
                Button { to = unit } label: {
                    ToolRow(name: UnitNames.unit(unit.name), value: converted(to: unit).map(Number.format) ?? "—")
                        .padding(.horizontal, 16)
                        .foregroundStyle(unit == to ? Color.onToolHero : Color.primary)
                        .background(unit == to ? Color.toolHero : .clear)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(unit == to ? .isSelected : [])
            }
        }
        .background(Color(platform: .cardBackground))
        .clipShape(.rect(cornerRadius: 28))
    }

    private func choose(_ chosen: UnitCatalog.Category) {
        category = chosen
        from = chosen.units[0]
        to = chosen.units[1]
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
}
