import AtomicCore
import SwiftUI

/// A named value. Shows "---" when the data has none, and a lock instead when it needs PRO.
struct ValueRow: View {
    @Environment(Entitlements.self) private var entitlements
    let titleKey: String
    let value: String?
    var isPro = false

    var body: some View {
        if isPro && !entitlements.hasPro {
            NavigationLink(value: Route.pro) {
                LabeledContent(label(titleKey)) { Label(L("get_pro_short"), systemImage: "lock.fill") }
            }
        } else {
            LabeledContent(label(titleKey)) {
                Text(value ?? "---")
                    .multilineTextAlignment(.trailing)
                    .textSelection(.enabled)
            }
        }
    }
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

/// The filter above a table: one chip per category. Pressing the chosen one again shows everything.
struct CategoryFilter: View {
    let options: [FilterOption]
    @Binding var selection: String?

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack {
                ForEach(options) { option in
                    let isSelected = selection == option.id
                    Button(option.title) { selection = isSelected ? nil : option.id }
                        .buttonStyle(.bordered)
                        .buttonBorderShape(.capsule)
                        .tint(isSelected ? Color.accentColor : Color.secondary)
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
        }
        .background(.bar)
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
    /// A search field that stays in sight. By default a list hides it until somebody pulls the list down.
    func tableSearch(text: Binding<String>, prompt: String) -> some View {
        searchable(text: text, placement: .navigationBarDrawer(displayMode: .always), prompt: prompt)
            .autocorrectionDisabled()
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

/// True when any of `texts` contains `query`, ignoring case and accents. An empty query matches.
func matches(_ query: String, _ texts: String...) -> Bool {
    let typed = query.trimmingCharacters(in: .whitespaces)
    return typed.isEmpty || texts.contains { $0.localizedStandardContains(typed) }
}
