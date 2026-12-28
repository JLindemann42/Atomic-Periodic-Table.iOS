import AtomicCore
import SwiftUI

/// One indicator at a time: the colours along the pH scale, and chips to choose which.
struct IndicatorTableView: View {
    @State private var indicator = Reference.shared.indicators[0]

    var body: some View {
        GroupedList {
            Section {
                VStack(spacing: 16) {
                    scale
                    HStack(alignment: .top, spacing: 4) {
                        zone("activity_ph_acid", "[H⁺] > [OH⁻]", "pH < \(indicator.acid)")
                        zone("activity_ph_neutral", "[H⁺] = [OH⁻]", "pH = \(indicator.neutral)")
                        zone("activity_ph_alkaline", "[H⁺] < [OH⁻]", "pH > \(indicator.alkali)")
                    }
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

    private var scale: some View {
        VStack(spacing: 4) {
            LinearGradient(stops: Self.gradients[indicator.id] ?? [], startPoint: .leading, endPoint: .trailing)
                .frame(height: 48)
                .clipShape(.rect(cornerRadius: 12))
                .accessibilityElement()
                .accessibilityLabel("\(indicator.acidColor), \(indicator.neutralColor), \(indicator.alkaliColor)")
            HStack(spacing: 0) {
                ForEach(0..<8) { step in
                    if step > 0 { Spacer(minLength: 0) }
                    Text(verbatim: "\(step * 2)")
                }
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(.secondary)
            .accessibilityHidden(true)
        }
    }

    private func zone(_ titleKey: String, _ ions: String, _ range: String) -> some View {
        VStack(spacing: 4) {
            Text(label(titleKey)).font(.title3.bold())
            Text(verbatim: ions)
            Text(verbatim: range).foregroundStyle(Color.accentColor)
        }
        .font(.footnote)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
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

    /// The colours along the scale from pH 0 to 14, the same as on Windows and the web. Neither has phenolphthalein:
    /// Android's two colours for it, grey for no colour, change over the range where it turns.
    private static let gradients: [String: [Gradient.Stop]] = [
        "bromothymol_blue": stops((0xFFE600, 0), (0x9EB22C, 0.43), (0x88BD44, 0.5), (0x0177A0, 0.75), (0x0032E7, 1)),
        "methyl_orange": stops((0xF63136, 0), (0xFFFF31, 0.35), (0xFFFF31, 1)),
        "congo_red": stops((0x002AC1, 0), (0x672FDA, 0.2), (0xFF0000, 0.4), (0xFF0000, 1)),
        "phenolphthalein": stops((0xCFCFCF, 0), (0xCFCFCF, 8.3 / 14), (0xF6528A, 10.0 / 14), (0xF6528A, 1)),
    ]

    private static func stops(_ stops: (UInt32, CGFloat)...) -> [Gradient.Stop] {
        stops.map { Gradient.Stop(color: Color(rgb: $0.0), location: $0.1) }
    }
}
