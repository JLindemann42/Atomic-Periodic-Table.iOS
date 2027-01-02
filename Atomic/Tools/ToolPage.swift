import AtomicCore
import SwiftUI

// What the calculators are made of: the result in a panel at the top, what it consists of in cards after it. The same
// order and sizes as on Android, Windows and the web; the glass is iOS's own.

extension Color {
    /// The panel with the result, and the text on it.
    static let toolHero = adaptive(light: 0xD9E2FF, dark: 0x003FA4)
    static let onToolHero = adaptive(light: 0x00184A, dark: 0xD9E2FF)

    private static let shares = [
        (adaptive(light: 0x0B3F8F, dark: 0xC9DCFF), adaptive(light: 0xFFFFFF, dark: 0x00184A)),
        (adaptive(light: 0x8DB7F5, dark: 0x3A66B8), adaptive(light: 0x00184A, dark: 0xFFFFFF)),
        (adaptive(light: 0x1C73E8, dark: 0x85AEEF), adaptive(light: 0xFFFFFF, dark: 0x00184A)),
    ]

    /// Three shades in turn for the parts of something, each with the colour of the text on it.
    static func share(_ index: Int) -> (background: Color, text: Color) { shares[index % shares.count] }
}

/// The page of a calculator: one column, or the result with what belongs to it on one side and the details on the other.
struct ToolPage<Main: View, Side: View>: View {
    let tool: Tool
    /// What the star saves, or nil while there is no result.
    let current: SavedResult?
    @ViewBuilder let main: () -> Main
    @ViewBuilder let side: () -> Side
    @Environment(\.pageWidth) private var width

    var body: some View {
        let isWide = width.hasTwoParts
        let layout = isWide
            ? AnyLayout(HStackLayout(alignment: .top, spacing: 24)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 24))
        ScrollView {
            layout {
                VStack(alignment: .leading, spacing: 16, content: main).frame(maxWidth: .infinity, alignment: .topLeading)
                VStack(alignment: .leading, spacing: 24, content: side).frame(maxWidth: .infinity, alignment: .topLeading)
            }
            .padding(.horizontal, isWide ? 24 : 16)
            .padding(.vertical, 12)
            .frame(maxWidth: 1200)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color(platform: .pageBackground))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { SaveButton(tool: tool, current: current) }
        }
    }
}

struct ToolHeading: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text).font(.title3.bold()).accessibilityAddTraits(.isHeader).padding(.horizontal, 8)
    }
}

extension View {
    /// The panel a result stands in.
    func toolHero() -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .foregroundStyle(Color.onToolHero)
            .background(Color.toolHero, in: .rect(cornerRadius: 32))
    }

    /// A card of rows.
    func toolCard() -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(Color(platform: .cardBackground), in: .rect(cornerRadius: 28))
    }

    /// A capsule of glass that can be pressed.
    func toolCapsule() -> some View {
        font(.subheadline.weight(.semibold))
            .lineLimit(1)
            .padding(.horizontal, 16)
            .frame(minHeight: 40)
            .contentShape(.capsule)
            .glassSurface()
    }
}

/// A large result, in one line however long it is.
struct ToolResult: View {
    /// A dash stands where there is none.
    let value: String?
    let unit: String
    @ScaledMetric private var size: CGFloat
    @ScaledMetric(relativeTo: .title2) private var unitSize: CGFloat = 22

    init(_ value: String?, unit: String = "", size: CGFloat = 48) {
        self.value = value
        self.unit = unit
        _size = ScaledMetric(wrappedValue: size, relativeTo: .largeTitle)
    }

    var body: some View {
        (Text(value ?? "—").font(.system(size: size, weight: .bold))
            + Text(value == nil || unit.isEmpty ? "" : " \(unit)").font(.system(size: unitSize, weight: .semibold)))
            .lineLimit(1)
            .minimumScaleFactor(0.35)
            .monospacedDigit()
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Where a formula or an equation is typed, in the panel with its result.
struct FormulaInput: View {
    let title: String
    let prompt: String
    @Binding var text: String

    var body: some View {
        HStack(spacing: 8) {
            TextField(title, text: $text, prompt: Text(verbatim: prompt))
                .formulaField()
                .textFieldStyle(.plain)
                .font(.title3.bold())
                .foregroundStyle(Color.primary)
                .submitLabel(.done)
            if !text.isEmpty {
                Button { text = "" } label: { Image(systemName: "xmark.circle.fill").font(.title3) }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .accessibilityLabel(L("calc_clear"))
            }
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 56)
        .glassSurface(cornerRadius: 20)
    }
}

/// A typed number, as large as it has room for.
struct NumberInput: View {
    let title: String
    @Binding var text: String
    @ScaledMetric private var size: CGFloat

    init(_ title: String, text: Binding<String>, size: CGFloat) {
        self.title = title
        _text = text
        _size = ScaledMetric(wrappedValue: size, relativeTo: .title)
    }

    var body: some View {
        TextField(title, text: $text, prompt: Text(verbatim: "0"))
            .keyboardType(.numbersAndPunctuation)
            .textFieldStyle(.plain)
            .font(.system(size: size, weight: .bold))
            .minimumScaleFactor(0.4)
            .submitLabel(.done)
    }
}

/// The unit of a number, with a menu of the others.
struct UnitPill<Unit: Hashable & Identifiable>: View {
    let title: String
    let units: [Unit]
    @Binding var selection: Unit
    let name: (Unit) -> String

    var body: some View {
        if units.count == 1 {
            Text(name(selection)).font(.subheadline.weight(.semibold)).padding(.horizontal, 16)
        } else {
            Menu {
                Picker(title, selection: $selection) {
                    ForEach(units) { Text(name($0)).tag($0) }
                }
                .pickerStyle(.inline)
            } label: {
                HStack(spacing: 6) {
                    Text(name(selection))
                    Image(systemName: "chevron.up.chevron.down").font(.caption2.bold())
                }
                .foregroundStyle(Color.primary)
                .toolCapsule()
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .menuIndicator(.hidden)
            .fixedSize()
            .accessibilityLabel(title)
            .accessibilityValue(name(selection))
        }
    }
}

/// One line of a card: what it is on the left, and how much on the right.
struct ToolRow: View {
    /// An element's symbol, and the place of its colour.
    var tile: (symbol: String, index: Int)?
    let name: String
    var detail: String?
    let value: String
    var valueDetail: String?
    @ScaledMetric(relativeTo: .headline) private var size: CGFloat = 44

    var body: some View {
        HStack(spacing: 14) {
            if let tile {
                let colour = Color.share(tile.index)
                Text(tile.symbol)
                    .font(.headline)
                    .minimumScaleFactor(0.5)
                    .foregroundStyle(colour.text)
                    .frame(width: size, height: size)
                    .background(colour.background, in: .rect(cornerRadius: 14))
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                if let detail { Text(detail).font(.subheadline).foregroundStyle(.secondary) }
            }
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 2) {
                Text(value).font(valueDetail == nil ? .headline : .title3.bold())
                if let valueDetail { Text(valueDetail).font(.subheadline).foregroundStyle(.secondary) }
            }
            .monospacedDigit()
        }
        .padding(.vertical, 8)
        .frame(minHeight: 52)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}
