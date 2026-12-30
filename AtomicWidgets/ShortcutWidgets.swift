import AtomicCore
import SwiftUI
import WidgetKit

/// Something that never changes.
struct StillEntry: TimelineEntry {
    let date = Date.now
}

struct StillProvider: TimelineProvider {
    func placeholder(in context: Context) -> StillEntry { StillEntry() }
    func getSnapshot(in context: Context, completion: @escaping (StillEntry) -> Void) { completion(StillEntry()) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<StillEntry>) -> Void) {
        completion(Timeline(entries: [StillEntry()], policy: .never))
    }
}

/// Opens Ask Atomic. Android's is a search field one row high, which iOS has no size for.
struct AskWidget: Widget {
    private var families: [WidgetFamily] {
        #if os(iOS)
        [.systemSmall, .accessoryCircular]
        #else
        [.systemSmall]
        #endif
    }

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "QuickAsk", provider: StillProvider()) { _ in
            AskWidgetView().widgetURL(WidgetLink.ask(nil).url)
        }
        .configurationDisplayName(L("ask_atomic"))
        .description(L("ai_quick_ask_description"))
        .supportedFamilies(families)
    }
}

private struct AskWidgetView: View {
    @Environment(\.widgetFamily) private var family

    var body: some View {
        #if os(iOS)
        if family == .accessoryCircular { circular } else { small }
        #else
        small
        #endif
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                drawing("ic_ai_mascot", size: 44)
                Spacer()
                drawing("ic_search", size: 20).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Text(L("ask_atomic")).font(.headline).lineLimit(2).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .containerBackground(for: .widget) { Color.adaptive(light: 0xD9E2FF, dark: 0x003FA4) }
    }

    #if os(iOS)
    private var circular: some View {
        ZStack {
            AccessoryWidgetBackground()
            drawing("ic_ai_mascot", size: 34)
        }
        .containerBackground(for: .widget) {}
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("ask_atomic"))
    }
    #endif
}

/// Android's four shortcuts. A small widget can only open one thing, so this is a medium one.
struct ShortcutsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "Shortcuts", provider: StillProvider()) { _ in ShortcutsWidgetView() }
            .configurationDisplayName(L("widget_quick_nav_title"))
            .description(L("element_quick_nav_description"))
            .supportedFamilies([.systemMedium])
            // The tiles have the widget's edge for themselves.
            .contentMarginsDisabled()
    }
}

private struct ShortcutsWidgetView: View {
    var body: some View {
        HStack(spacing: 8) {
            shortcut(L("widget_nav_table"), "ic_grid", .table)
            shortcut(L("widget_nav_quiz"), "ic_flashcards", .games)
            shortcut(L("widget_nav_ai"), "ic_ai_mascot", .ask(nil))
            shortcut(L("widget_nav_molar"), "ic_calculator", .molarMass)
        }
        .padding(12)
        .containerBackground(.background, for: .widget)
    }

    private func shortcut(_ name: String, _ icon: String, _ link: WidgetLink) -> some View {
        Link(destination: link.url) {
            VStack(spacing: 8) {
                drawing(icon, size: 30)
                Text(name).font(.caption.bold()).lineLimit(1).minimumScaleFactor(0.7)
            }
            .padding(4)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .surface(.adaptive(light: 0xDDE2FA, dark: 0x404659), in: .rect(cornerRadius: 16))
        }
    }
}
