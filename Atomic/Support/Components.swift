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
                LabeledContent(label(titleKey)) { Label { Text(L("get_pro_short")) } icon: { Icon("ic_lock", size: 18) } }
            }
        } else if values.count == 1 {
            LabeledContent(label(titleKey)) { text(values[0]).multilineTextAlignment(alignment(of: values[0])) }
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

    /// An iPhone and an iPad put a value that is too long for the line under its title, where it starts as the title does.
    /// One of several short lines stays at the end, and so does every value on a Mac.
    private func alignment(of value: String?) -> TextAlignment {
        #if os(iOS)
        value?.contains("\n") == true ? .trailing : .leading
        #else
        .trailing
        #endif
    }

    private func text(_ value: String?) -> some View { Text(value ?? "---").textSelection(.enabled) }
}

/// An element's symbol on its group's colour.
struct SymbolBadge: View {
    let element: Element

    var body: some View {
        Text(element.symbol)
            .font(.system(.headline, design: .rounded))
            .frame(width: 44, height: 44)
            .tileSurface(.tile(ElementCategory(number: element.number)), cornerRadius: 11)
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
                    .buttonStyle(ChipStyle(isSelected: isSelected))
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
    }
}

/// One capsule of glass with chips that scroll sideways in it and, at its end, a button that stays.
struct ChipBar<Chips: View, Accessory: View>: View {
    @ViewBuilder let chips: () -> Chips
    @ViewBuilder let accessory: () -> Accessory

    private static var fade: CGFloat { 28 }

    var body: some View {
        HStack(spacing: 0) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4, content: chips).padding(.leading, 6).padding(.trailing, Self.fade)
            }
            // A page keeps its margins to itself, those of a text and that below for a floating button.
            .contentMargins(.all, 0, for: .scrollContent)
            .mask {
                // The chips fade out at the end, which says that there are more.
                HStack(spacing: 0) {
                    Rectangle()
                    LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing)
                        .flipsForRightToLeftLayoutDirection(true)
                        .frame(width: Self.fade)
                }
            }
            accessory()
        }
        .frame(height: 48)
        .clipShape(.capsule)
        .glassSurface()
    }
}

extension ChipBar where Accessory == EmptyView {
    init(@ViewBuilder chips: @escaping () -> Chips) { self.init(chips: chips, accessory: { EmptyView() }) }
}

struct ChipStyle: ButtonStyle {
    var isSelected = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.medium))
            .lineLimit(1)
            .padding(.horizontal, 14)
            .frame(height: 36)
            .foregroundStyle(isSelected ? Color.onAccent : Color.primary)
            .background(isSelected ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.quaternary), in: .capsule)
            .contentShape(.capsule)
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

struct WikipediaLink: View {
    let address: String?

    var body: some View {
        if let url = address.flatMap(URL.init(string:)) {
            Link(destination: url) { Label { Text(verbatim: "Wikipedia") } icon: { Icon("ic_wikipedia_logo") } }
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
    @Environment(\.pageWidth) private var width
    @State private var isSearching = false

    func body(content: Content) -> some View {
        #if os(macOS)
        content.searchable(text: $text, prompt: prompt).autocorrectionDisabled()
        #else
        // A wide bar has room for the field itself.
        content
            .searchable(
                text: $text, isPresented: $isSearching, placement: width.hasTwoParts ? .automatic : .navigationBarDrawer,
                prompt: prompt
            )
            .autocorrectionDisabled()
            .toolbar {
                if !width.hasTwoParts {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { isSearching = true } label: { Label(prompt, image: "ic_search") }
                    }
                }
            }
        #endif
    }
}

/// True when any of `texts` contains `query`, ignoring case and accents. An empty query matches.
func matches(_ query: String, _ texts: String...) -> Bool {
    let typed = query.trimmingCharacters(in: .whitespaces)
    return typed.isEmpty || texts.contains { $0.localizedStandardContains(typed) }
}
