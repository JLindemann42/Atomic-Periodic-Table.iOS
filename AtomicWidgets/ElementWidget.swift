import AtomicCore
import SwiftUI
import WidgetKit

/// Element of the Day: the element's tile, and what there is to say about it where there is room.
struct ElementWidget: Widget {
    private var families: [WidgetFamily] {
        #if os(iOS)
        [.systemSmall, .systemMedium, .systemLarge, .accessoryInline, .accessoryCircular, .accessoryRectangular]
        #else
        [.systemSmall, .systemMedium, .systemLarge]
        #endif
    }

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ElementOfTheDay", provider: DailyProvider()) { entry in
            ElementWidgetView(entry: entry)
                .widgetURL(WidgetLink.element(entry.element.key).url)
        }
        .configurationDisplayName(L("element_of_the_day"))
        .description(L("element_of_the_day_description"))
        .supportedFamilies(families)
    }
}

private struct ElementWidgetView: View {
    let entry: DailyEntry
    @Environment(\.widgetFamily) private var family

    private var element: DailyElement { entry.element }
    private var category: ElementCategory { ElementCategory(number: entry.number) }

    var body: some View {
        #if os(iOS)
        switch family {
        case .accessoryInline:
            Text(verbatim: "\(element.symbol) · \(element.name)").containerBackground(for: .widget) {}
        case .accessoryCircular: circular
        case .accessoryRectangular: rectangular
        default: home
        }
        #else
        home
        #endif
    }

    private var home: some View {
        Group {
            switch family {
            case .systemMedium: medium
            case .systemLarge: large
            default: small
            }
        }
        .containerBackground(for: .widget) { Color.tile(category) }
    }

    // MARK: Home Screen

    private var small: some View {
        VStack(spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                title
                Spacer(minLength: 0)
                Text(verbatim: "\(entry.number)").font(.footnote.bold())
            }
            symbol(size: 60).frame(maxWidth: .infinity, maxHeight: .infinity)
            Text(element.name).font(.headline).lineLimit(1).minimumScaleFactor(0.7)
            Text(element.group).font(.caption).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
        }
    }

    private var medium: some View {
        HStack(spacing: 14) {
            tile(width: 84, symbolSize: 44).frame(maxHeight: .infinity)
            VStack(alignment: .leading, spacing: 2) {
                title
                Text(element.name).font(.headline).lineLimit(1).minimumScaleFactor(0.7)
                // Cut at the last line that fits.
                Text(element.text).font(.caption).padding(.top, 2).frame(maxHeight: .infinity, alignment: .top)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var large: some View {
        VStack(alignment: .leading, spacing: 10) {
            title
            HStack(spacing: 12) {
                tile(width: 72, symbolSize: 36).frame(height: 72)
                VStack(alignment: .leading, spacing: 2) {
                    Text(element.name).font(.title2.bold()).lineLimit(1).minimumScaleFactor(0.7)
                    Text(element.group).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Text(element.text).font(.subheadline).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    private var title: some View {
        Text(L("element_of_the_day")).font(.caption2).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
    }

    private func symbol(size: CGFloat) -> some View {
        Text(element.symbol)
            .font(.system(size: size, weight: .bold))
            .lineLimit(1)
            .minimumScaleFactor(0.4)
            // Takes the tint on a Home Screen that has one.
            .widgetAccentable()
    }

    private func tile(width: CGFloat, symbolSize: CGFloat) -> some View {
        VStack(spacing: 0) {
            symbol(size: symbolSize)
            Text(verbatim: "\(entry.number)").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
        }
        .padding(6)
        .frame(width: width)
        .frame(maxHeight: .infinity)
        .background(Color(platform: .systemBackground).opacity(0.55), in: .rect(cornerRadius: 16))
        .accessibilityElement(children: .combine)
    }

    // MARK: Lock Screen

    #if os(iOS)
    private var circular: some View {
        ZStack {
            // Not as the container's background, which the Lock Screen takes away.
            AccessoryWidgetBackground()
            VStack(spacing: -2) {
                Text(verbatim: "\(entry.number)").font(.system(size: 11, weight: .medium))
                Text(element.symbol).font(.system(size: 24, weight: .bold)).lineLimit(1).minimumScaleFactor(0.6).widgetAccentable()
            }
        }
        .containerBackground(for: .widget) {}
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(element.name)
    }

    private var rectangular: some View {
        HStack(spacing: 8) {
            Text(element.symbol).font(.system(size: 32, weight: .bold)).lineLimit(1).minimumScaleFactor(0.6).widgetAccentable()
            VStack(alignment: .leading, spacing: 0) {
                Text(element.name).font(.headline).lineLimit(1).minimumScaleFactor(0.7)
                Text(verbatim: "\(entry.number) · \(element.group)").font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .containerBackground(for: .widget) {}
    }
    #endif
}
