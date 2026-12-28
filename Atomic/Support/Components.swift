import AtomicCore
import SwiftUI

/// A named value, or two to compare. Shows "---" when the data has none, and a lock instead when it needs PRO.
struct ValueRow: View {
    @Environment(Entitlements.self) private var entitlements
    let titleKey: String
    let values: [String?]
    let isPro: Bool

    init(titleKey: String, values: [String?], isPro: Bool = false) {
        self.titleKey = titleKey
        self.values = values
        self.isPro = isPro
    }

    init(titleKey: String, value: String?) { self.init(titleKey: titleKey, values: [value]) }

    var body: some View {
        if isPro && !entitlements.hasPro {
            NavigationLink(value: Route.pro) {
                LabeledContent(label(titleKey)) { Label(L("get_pro_short"), systemImage: "lock.fill") }
            }
        } else if values.count == 1 {
            LabeledContent(label(titleKey)) { text(values[0]).multilineTextAlignment(.trailing) }
        } else {
            VStack(alignment: .leading, spacing: 4) {
                Text(label(titleKey)).font(.subheadline)
                HStack(alignment: .top, spacing: 12) {
                    ForEach(values.indices, id: \.self) { index in
                        text(values[index]).frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .foregroundStyle(.secondary)
            }
        }
    }

    private func text(_ value: String?) -> some View { Text(value ?? "---").textSelection(.enabled) }
}

/// An element's symbol on its group's colour.
struct SymbolBadge: View {
    let element: Element

    var body: some View {
        Text(element.symbol)
            .font(.headline)
            .frame(width: 44, height: 44)
            .background(Color.tile(ElementCategory(number: element.number)), in: .rect(cornerRadius: 10))
            .accessibilityHidden(true)
    }
}

struct FilterOption: Identifiable {
    /// The category as the data writes it.
    let id: String
    /// The text shown for it.
    let title: String

    init(_ id: String, _ title: String) {
        self.id = id
        self.title = title
    }
}

/// The filter under a table's title: one chip per category. Pressing the chosen one again shows everything.
struct CategoryFilter: View {
    let options: [FilterOption]
    @Binding var selection: String?

    var body: some View {
        ChipBar {
            ForEach(options) { option in
                let isSelected = selection == option.id
                Button(option.title) { selection = isSelected ? nil : option.id }
                    .glassButton(isProminent: isSelected)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }
}

/// A row of glass chips that scrolls sideways.
struct ChipBar<Chips: View>: View {
    @ViewBuilder let chips: () -> Chips

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            GlassGroup { HStack(content: chips) }
                .buttonBorderShape(.capsule)
                .padding(.horizontal)
                .padding(.vertical, 8)
        }
        // Glass has a shadow, which the scroll view would cut off.
        .scrollClipDisabled()
        // Beside something else, a scroll view takes all the height it is offered.
        .fixedSize(horizontal: false, vertical: true)
    }
}

struct WikipediaLink: View {
    let address: String?

    var body: some View {
        if let url = address.flatMap(URL.init(string:)) {
            Link(destination: url) { Label("Wikipedia", systemImage: "book") }
        }
    }
}

extension View {
    /// Search where Android has it: a button at the top that opens the field.
    func tableSearch(text: Binding<String>, prompt: String) -> some View {
        modifier(TableSearch(text: text, prompt: prompt))
    }

    /// The "no results" page over an empty list.
    @ViewBuilder
    func emptySearch(_ isEmpty: Bool) -> some View {
        overlay {
            if isEmpty {
                ContentUnavailableView(
                    L("no_results"), systemImage: "magnifyingglass", description: Text(L("try_another_search"))
                )
            }
        }
    }
}

private struct TableSearch: ViewModifier {
    @Binding var text: String
    let prompt: String
    @State private var isSearching = false

    func body(content: Content) -> some View {
        content
            .searchable(text: $text, isPresented: $isSearching, placement: .navigationBarDrawer, prompt: prompt)
            .autocorrectionDisabled()
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(prompt, systemImage: "magnifyingglass") { isSearching = true }
                }
            }
    }
}

/// True when any of `texts` contains `query`, ignoring case and accents. An empty query matches.
func matches(_ query: String, _ texts: String...) -> Bool {
    let typed = query.trimmingCharacters(in: .whitespaces)
    return typed.isEmpty || texts.contains { $0.localizedStandardContains(typed) }
}
