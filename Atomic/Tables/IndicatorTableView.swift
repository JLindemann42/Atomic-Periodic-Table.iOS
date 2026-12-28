import AtomicCore
import SwiftUI

/// One indicator at a time: the colours along the pH scale, and chips to choose which.
struct IndicatorTableView: View {
    @State private var indicator = Reference.shared.indicators[0]

    var body: some View {
        List {
            Section {
                HStack(alignment: .top, spacing: 4) {
                    zone("activity_ph_acid", indicator.acidColor, "< \(indicator.acid)")
                    zone("activity_ph_neutral", indicator.neutralColor, indicator.neutral)
                    zone("activity_ph_alkaline", indicator.alkaliColor, "> \(indicator.alkali)")
                }
                // The scale runs from acid to alkaline in every language.
                .environment(\.layoutDirection, .leftToRight)
                .padding(.vertical, 8)
            } footer: {
                // The footer is set in like text; the bar is as wide as the card above it.
                ChipBar {
                    ForEach(Reference.shared.indicators, id: \.self) { option in
                        Button(name(of: option)) { withAnimation { indicator = option } }
                            .buttonStyle(ChipStyle(isSelected: option == indicator))
                            .accessibilityAddTraits(option == indicator ? .isSelected : [])
                    }
                }
                .textCase(nil)
                .padding(.horizontal, -16)
                .padding(.top, 8)
            }
        }
    }

    private func zone(_ titleKey: String, _ colour: String, _ range: String) -> some View {
        VStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 12)
                .fill(Self.colours[colour] ?? .clear)
                .frame(height: 96)
                .accessibilityLabel(colour)
            Text(label(titleKey)).font(.headline)
            Text("pH \(range)").font(.subheadline).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func name(of indicator: Reference.Indicator) -> String {
        switch indicator.id {
        case "bromothymol_blue": label("activity_ph_bromothymol_blue")
        case "methyl_orange": label("activity_ph_methyl_orange")
        case "congo_red": label("activity_ph_congo_red")
        case "phenolphthalein": label("activity_ph_phenolphthalein")
        default: indicator.id
        }
    }

    /// Android's colours. "colorless" is a grey, because white would not show.
    private static let colours: [String: Color] = [
        "red": Color(rgb: 0xF32B1C), "orange": Color(rgb: 0xFF5722), "yellow": Color(rgb: 0xFFEB3B),
        "green": Color(rgb: 0x388E3C), "blue": Color(rgb: 0x0D47A1), "purple": Color(rgb: 0x6027C5),
        "pink": Color(rgb: 0xF6528A), "colorless": Color(rgb: 0xCFCFCF),
    ]
}
