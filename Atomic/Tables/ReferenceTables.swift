import AtomicCore
import SwiftUI

/// A searchable list with a filter above it: what most of the reference tables are.
private struct FilteredList<Item: Hashable, Row: View>: View {
    let items: [Item]
    var filters: [FilterOption] = []
    var categories: (Item) -> [String] = { _ in [] }
    let promptKey: String
    let text: (Item) -> String
    @ViewBuilder let row: (Item) -> Row

    @State private var query = ""
    @State private var category: String?

    private var shown: [Item] {
        items.filter { item in
            matches(query, text(item)) && (category.map { categories(item).contains($0) } ?? true)
        }
    }

    var body: some View {
        let shown = self.shown
        List(shown, id: \.self) { row($0) }
            .emptySearch(shown.isEmpty)
            .searchable(text: $query, prompt: L(promptKey))
            .autocorrectionDisabled()
            .safeAreaInset(edge: .top, spacing: 0) {
                if !filters.isEmpty { CategoryFilter(options: filters, selection: $category) }
            }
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
            VStack(alignment: .leading, spacing: 4) {
                Text(constant.name).font(.headline)
                Text(ElementFormat.superscripted(value(of: constant))).textSelection(.enabled)
                if constant.info != "-" { Text(constant.info).font(.caption).foregroundStyle(.secondary) }
            }
        }
    }

    private func value(of constant: Reference.Constant) -> String {
        constant.unit == "-" ? constant.value : "\(constant.value) \(constant.unit)"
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
            VStack(alignment: .leading, spacing: 8) {
                Text(equation.title).font(.headline)
                Image(equation.image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: 80)
                    .accessibilityLabel(equation.title)
                if !equation.info.isEmpty { Text(equation.info).font(.caption).foregroundStyle(.secondary) }
            }
        }
    }
}

struct PoissonTableView: View {
    /// Nothing stretches less than 0 or, being isotropic, more than 0.5.
    private static let maximum = 0.5

    var body: some View {
        FilteredList(
            items: Reference.shared.poisson,
            filters: [
                FilterOption("rock", L("chip_rocks")), FilterOption("soil", L("chip_soils")),
                FilterOption("mineral", L("chip_minerals")),
            ],
            categories: { [$0.type] },
            promptKey: "poi_search_hint",
            text: { $0.name }
        ) { material in
            VStack(alignment: .leading) {
                LabeledContent(material.name, value: range(of: material))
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
                .accessibilityHidden(true)
            }
        }
    }

    private func range(of material: Reference.Poisson) -> String {
        material.start == material.end ? "\(material.start)" : "\(material.start)–\(material.end)"
    }
}

struct GeologyTableView: View {
    var body: some View {
        FilteredList(items: Reference.shared.geology, promptKey: "geo_search_hint", text: { $0.name }) { rock in
            DisclosureGroup {
                ValueRow(titleKey: "type_label", value: rock.type)
                ValueRow(titleKey: "group_label", value: rock.group)
                ValueRow(titleKey: "color_label", value: rock.color)
                ValueRow(titleKey: "streak_label", value: rock.streak)
                ValueRow(titleKey: "cristal_structure_label", value: rock.crystal)
                ValueRow(titleKey: "hardness_label", value: rock.hardness)
                ValueRow(titleKey: "density_label", value: rock.density)
                ValueRow(titleKey: "magnetism_label", value: rock.magnetism)
                Text(rock.hydrochloride).foregroundStyle(.secondary)
            } label: {
                VStack(alignment: .leading) {
                    Text(rock.name)
                    Text(rock.group).font(.caption).foregroundStyle(.secondary)
                }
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
                DisclosureGroup {
                    Text(alloy.info)
                    NavigationLink(value: Route.element(alloy.base)) {
                        LabeledContent(label("base_label"), value: name(of: alloy.base, in: table))
                    }
                    WikipediaLink(address: alloy.wiki)
                } label: {
                    VStack(alignment: .leading) {
                        Text(alloy.name)
                        Text(alloy.composition).font(.caption).foregroundStyle(.secondary)
                    }
                }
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
            DisclosureGroup(term.heading) {
                Text(term.text).textSelection(.enabled)
                WikipediaLink(address: term.wiki)
            }
        }
    }
}
