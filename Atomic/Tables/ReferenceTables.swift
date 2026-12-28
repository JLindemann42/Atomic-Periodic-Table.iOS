import AtomicCore
import SwiftUI

/// A searchable list with a filter under its title: what most of the reference tables are. A row with details opens
/// them in a panel.
private struct FilteredList<Item: Hashable, Row: View, Detail: View>: View {
    private struct Selection: Identifiable {
        let id: Item
    }

    let items: [Item]
    let filters: [FilterOption]
    let categories: (Item) -> [String]
    let promptKey: String
    let text: (Item) -> String
    let row: (Item) -> Row
    let detail: ((Item) -> Detail)?

    @State private var query = ""
    @State private var category: String?
    @State private var selection: Selection?

    init(
        items: [Item], filters: [FilterOption] = [], categories: @escaping (Item) -> [String] = { _ in [] },
        promptKey: String, text: @escaping (Item) -> String, @ViewBuilder row: @escaping (Item) -> Row,
        @ViewBuilder detail: @escaping (Item) -> Detail
    ) {
        self.items = items
        self.filters = filters
        self.categories = categories
        self.promptKey = promptKey
        self.text = text
        self.row = row
        self.detail = detail
    }

    private var shown: [Item] {
        items.filter { item in
            matches(query, text(item)) && (category.map { categories(item).contains($0) } ?? true)
        }
    }

    var body: some View {
        let shown = self.shown
        List(shown, id: \.self) { item in
            if detail == nil {
                row(item)
            } else {
                Button { selection = Selection(id: item) } label: { row(item).contentShape(.rect) }.buttonStyle(.plain)
            }
        }
        .emptySearch(shown.isEmpty)
        .tableSearch(text: $query, prompt: L(promptKey))
        .topBar { if !filters.isEmpty { CategoryFilter(options: filters, selection: $category) } }
        .sheet(item: $selection) { selected in
            if let detail { List { detail(selected.id) }.panel(title: text(selected.id)) }
        }
    }
}

extension FilteredList where Detail == EmptyView {
    init(
        items: [Item], filters: [FilterOption] = [], categories: @escaping (Item) -> [String] = { _ in [] },
        promptKey: String, text: @escaping (Item) -> String, @ViewBuilder row: @escaping (Item) -> Row
    ) {
        self.items = items
        self.filters = filters
        self.categories = categories
        self.promptKey = promptKey
        self.text = text
        self.row = row
        detail = nil
    }
}

struct ConstantTableView: View {
    var body: some View {
        FilteredList(
            items: Reference.shared.constants,
            filters: [
                FilterOption("mathematics", L("chip_math")), FilterOption("physics", L("chip_physics")),
                FilterOption("water", L("chip_water")),
            ],
            categories: { [$0.category] },
            promptKey: "constants_search",
            text: { $0.name }
        ) { constant in
            LabeledContent {
                if constant.unit != "-" { Text(ElementFormat.superscripted(constant.unit)) }
            } label: {
                Text(constant.name)
                Text(ElementFormat.superscripted(constant.value)).textSelection(.enabled)
                if constant.info != "-" { Text(constant.info) }
            }
        }
    }
}

struct EquationTableView: View {
    private static let filters: [FilterOption] = {
        var seen = Set<String>()
        return Reference.shared.equations.map(\.category).filter { seen.insert($0).inserted }
            .map { FilterOption($0, $0) }
    }()

    var body: some View {
        FilteredList(
            items: Reference.shared.equations,
            filters: Self.filters,
            categories: { [$0.category] },
            promptKey: "activity_formulas_search",
            text: { $0.title }
        ) { equation in
            HStack {
                Text(equation.title)
                Spacer()
                picture(of: equation).frame(width: 120, height: 44).accessibilityHidden(true)
            }
        } detail: { equation in
            picture(of: equation).frame(maxWidth: .infinity).frame(height: 120).accessibilityLabel(equation.title)
            if !equation.info.isEmpty { Text(equation.info).textSelection(.enabled) }
        }
    }
}

private extension EquationTableView {
    func picture(of equation: Reference.Equation) -> some View { Image(equation.image).resizable().scaledToFit() }
}

struct PoissonTableView: View {
    /// Nothing stretches less than 0 or, being isotropic, more than 0.5.
    private static let maximum = 0.5

    var body: some View {
        FilteredList(
            items: Reference.shared.poisson,
            filters: Self.filters,
            categories: { [$0.type] },
            promptKey: "poi_search_hint",
            text: { $0.name }
        ) { material in
            LabeledContent {
                Text(name(of: material.type))
            } label: {
                Text(material.name)
                Text(range(of: material))
            }
        } detail: { material in
            VStack(alignment: .leading, spacing: 12) {
                Text(range(of: material)).font(.title2.bold())
                GeometryReader { space in
                    let scale = Double(space.size.width) / Self.maximum
                    ZStack(alignment: .leading) {
                        Capsule().fill(.quaternary)
                        Capsule().fill(Color.accentColor)
                            .frame(width: CGFloat(max(6, (material.end - material.start) * scale)))
                            .offset(x: CGFloat(material.start * scale))
                    }
                }
                .frame(height: 6)
                HStack {
                    ForEach(0...5, id: \.self) { tenth in
                        Text(verbatim: "0.\(tenth)")
                        if tenth < 5 { Spacer() }
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            // The scale runs from 0 in every language.
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(range(of: material))
        }
    }

    private static let filters = [
        FilterOption("rock", L("chip_rocks")), FilterOption("soil", L("chip_soils")),
        FilterOption("mineral", L("chip_minerals")),
    ]

    private func name(of type: String) -> String { Self.filters.first { $0.id == type }?.title ?? type }

    private func range(of material: Reference.Poisson) -> String {
        material.start == material.end ? "\(material.start)" : "\(material.start)–\(material.end)"
    }
}

struct GeologyTableView: View {
    var body: some View {
        FilteredList(items: Reference.shared.geology, promptKey: "geo_search_hint", text: { $0.name }) { rock in
            LabeledContent {
                Text(rock.type)
            } label: {
                Text(rock.name)
                Text(rock.group)
            }
        } detail: { rock in
            Group {
                ValueRow(titleKey: "type_label", value: rock.type)
                ValueRow(titleKey: "group_label", value: rock.group)
                ValueRow(titleKey: "color_label", value: rock.color)
                ValueRow(titleKey: "streak_label", value: rock.streak)
                ValueRow(titleKey: "cristal_structure_label", value: rock.crystal)
                ValueRow(titleKey: "hardness_label", value: rock.hardness)
                ValueRow(titleKey: "density_label", value: rock.density)
                ValueRow(titleKey: "magnetism_label", value: rock.magnetism)
                Text(rock.hydrochloride).foregroundStyle(.secondary)
            }
        }
    }
}

struct AlloyTableView: View {
    var body: some View {
        WithElements { table in
            FilteredList(
                items: Reference.shared.alloys,
                filters: bases(in: table),
                categories: { [$0.base] },
                promptKey: "search",
                text: { $0.name }
            ) { alloy in
                LabeledContent {
                    Text(name(of: alloy.base, in: table))
                } label: {
                    Text(alloy.name)
                    Text(alloy.composition)
                }
            } detail: { alloy in
                ValueRow(titleKey: "base_label", value: name(of: alloy.base, in: table))
                Text(alloy.composition)
                Text(alloy.info)
                WikipediaLink(address: alloy.wiki)
                OpenElementButton(key: alloy.base)
            }
        }
    }

    private func name(of base: String, in table: ElementTable) -> String { table.element(key: base)?.name ?? base }

    private func bases(in table: ElementTable) -> [FilterOption] {
        var seen = Set<String>()
        return Reference.shared.alloys.map(\.base).filter { seen.insert($0).inserted }
            .map { FilterOption($0, name(of: $0, in: table)) }
    }
}

/// Leaves the panel it is in for the element's page.
private struct OpenElementButton: View {
    let key: String
    @Environment(\.dismiss) private var dismiss
    @Environment(\.push) private var push

    var body: some View {
        Button(L("open_base_element")) {
            dismiss()
            push(.element(key))
        }
    }
}

/// A tool on Android, and so here too.
struct DictionaryView: View {
    var body: some View {
        FilteredList(
            items: Reference.shared.dictionary,
            filters: [
                FilterOption("chemistry", L("chip_chemistry")), FilterOption("physics", L("chip_physics")),
                FilterOption("math", L("chip_math")), FilterOption("reactions", L("chip_reactions")),
            ],
            categories: { $0.categories },
            promptKey: "dictionary_search",
            text: { $0.heading }
        ) { term in
            VStack(alignment: .leading, spacing: 8) {
                Text(term.heading).font(.headline)
                Text(term.text).foregroundStyle(.secondary).textSelection(.enabled)
                WikipediaLink(address: term.wiki)
                    .glassButton()
                    .buttonBorderShape(.capsule)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
    }
}
