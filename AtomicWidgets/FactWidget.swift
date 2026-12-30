import AtomicCore
import SwiftUI
import WidgetKit

/// Science Daily: a fact a day, which a tap asks Ask Atomic about.
struct FactWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ScienceDaily", provider: DailyProvider()) { entry in
            FactWidgetView(fact: entry.fact).widgetURL(WidgetLink.ask(entry.fact).url)
        }
        .configurationDisplayName(L("science_daily_title"))
        .description(L("science_daily_description"))
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

private struct FactWidgetView: View {
    let fact: String
    @Environment(\.widgetFamily) private var family

    var body: some View {
        VStack(spacing: 6) {
            Text(L("science_daily_title"))
                .font(.caption2.bold())
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(fact)
                .font(family == .systemSmall ? .footnote : family == .systemLarge ? .title3 : .callout)
                .minimumScaleFactor(0.8)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            // The whole widget is the button, so in the small one the fact can have its room.
            if family != .systemSmall {
                Text(L("widget_ask_science_ai"))
                    .font(.caption.bold())
                    .lineLimit(1)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .overlay { Capsule().strokeBorder(Color.primary.opacity(0.5), lineWidth: 1) }
                    .widgetAccentable()
            }
        }
        .containerBackground(for: .widget) { Color.adaptive(light: 0xFED7F9, dark: 0x5A3D59) }
    }
}
