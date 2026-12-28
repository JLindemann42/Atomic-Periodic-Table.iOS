import AtomicCore
import SwiftUI

struct IndicatorTableView: View {
    var body: some View {
        List {
            ForEach(Reference.shared.indicators, id: \.self) { indicator in
                Section(name(of: indicator)) {
                    row("activity_ph_acid", indicator.acidColor, "pH < \(indicator.acid)")
                    row("activity_ph_neutral", indicator.neutralColor, "pH \(indicator.neutral)")
                    row("activity_ph_alkaline", indicator.alkaliColor, "pH > \(indicator.alkali)")
                }
            }
        }
    }

    private func row(_ titleKey: String, _ colour: String, _ range: String) -> some View {
        LabeledContent {
            Text(range)
        } label: {
            HStack {
                RoundedRectangle(cornerRadius: 6)
                    .fill(Self.colours[colour] ?? .clear)
                    .frame(width: 32, height: 32)
                    .accessibilityLabel(colour)
                Text(label(titleKey))
            }
        }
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
