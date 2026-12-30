import Foundation

/// An element as the widgets show it, in the app's language.
public struct DailyElement: Codable, Equatable, Sendable {
    public let key: String
    public let symbol: String
    public let name: String
    /// The name of its group, "Noble Gases".
    public let group: String
    public let description: String
    /// Where it stands out among the elements, if it does.
    public let fact: String?

    public init(key: String, symbol: String, name: String, group: String, description: String, fact: String?) {
        self.key = key
        self.symbol = symbol
        self.name = name
        self.group = group
        self.description = description
        self.fact = fact
    }

    /// The fact and then the description, as on Android.
    public var text: String { [fact, description].compactMap { $0 }.joined(separator: "\n") }
}

/// What the widgets show, which changes each day by Android's rules, so that every device has the same element and fact.
/// `tools/port/widgets.mjs` writes the files.
public struct DailyContent: Codable, Sendable {
    /// By atomic number.
    public let elements: [DailyElement]
    /// Android's own facts.
    public let facts: [String]
    /// Facts read off the data: the top and the bottom of each property.
    public let dataFacts: [String]

    public init(json: Data) throws {
        self = try JSONDecoder().decode(DailyContent.self, from: json)
    }

    /// The atomic number of the day's element: hydrogen on 1 January, and over again after the last.
    public func number(on date: Date, in zone: TimeZone = .current) -> Int {
        elements.isEmpty ? 0 : (Self.day(of: date, in: zone) - 1) % elements.count + 1
    }

    public func element(on date: Date, in zone: TimeZone = .current) -> DailyElement? {
        elements.isEmpty ? nil : elements[number(on: date, in: zone) - 1]
    }

    /// On even days a fact read off the data, on odd days one of Android's own.
    public func fact(on date: Date, in zone: TimeZone = .current) -> String? {
        let day = Self.day(of: date, in: zone)
        let list = day % 2 == 0 && !dataFacts.isEmpty ? dataFacts : facts
        return list.isEmpty ? nil : list[day / 2 % list.count]
    }

    /// The day of the year from 1, by the calendar that Android counts with whatever the user's own is.
    static func day(of date: Date, in zone: TimeZone) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar.ordinality(of: .day, in: .year, for: date) ?? 1
    }
}
