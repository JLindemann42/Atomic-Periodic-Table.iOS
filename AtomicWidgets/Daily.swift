import AtomicCore
import Foundation
import WidgetKit

struct DailyEntry: TimelineEntry {
    let date: Date
    let element: DailyElement
    let number: Int
    let fact: String
}

/// One entry a day, each from midnight.
struct DailyProvider: TimelineProvider {
    /// How many days are handed over at a time.
    private static let days = 7

    /// Now, and the midnights after it.
    static var dates: [Date] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        return [.now] + (1..<days).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
    }

    func placeholder(in context: Context) -> DailyEntry { Self.entry(.now) }

    /// Also what the widget gallery shows, so it has today's element and not an example.
    func getSnapshot(in context: Context, completion: @escaping (DailyEntry) -> Void) {
        completion(Self.entry(.now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DailyEntry>) -> Void) {
        completion(Timeline(entries: Self.dates.map(Self.entry), policy: .atEnd))
    }

    private static func entry(_ date: Date) -> DailyEntry {
        guard let content, let element = content.element(on: date), let fact = content.fact(on: date) else {
            return DailyEntry(date: date, element: hydrogen, number: 1, fact: "")
        }
        return DailyEntry(date: date, element: element, number: content.number(on: date), fact: fact)
    }

    /// The language that the app is shown in.
    static let language = Bundle.main.preferredLocalizations.first?.split(separator: "-").first.map(String.init) ?? "en"

    static let content: DailyContent? = {
        let file = Bundle.main.url(forResource: "daily-\(DailyProvider.language)", withExtension: "json")
            ?? Bundle.main.url(forResource: "daily-en", withExtension: "json")
        return file.flatMap { try? Data(contentsOf: $0) }.flatMap { try? DailyContent(json: $0) }
    }()

    /// For a build without the files.
    private static let hydrogen = DailyElement(
        key: "hydrogen", symbol: "H", name: "Hydrogen", group: "", description: "", fact: nil
    )
}
