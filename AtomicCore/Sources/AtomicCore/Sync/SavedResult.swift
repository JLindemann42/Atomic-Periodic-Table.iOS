import Foundation

/// A result that the user keeps in a tool. All the platforms keep the same ones, by the same key.
public struct SavedResult: Codable, Equatable, Identifiable, Sendable {
    /// Where the account keeps them, one list for each tool.
    public enum Kind: String, CaseIterable, Codable, Sendable {
        case compounds, equations, idealGas, unitConversions

        fileprivate var fields: (key: String, value: String) {
            switch self {
            case .compounds: ("formula", "molarMass")
            case .equations: ("input", "balanced")
            case .idealGas: ("summary", "result")
            // Its key is made of four fields, and its value is a number.
            case .unitConversions: ("", "convertedValue")
            }
        }
    }

    /// What the result is of: the formula, the equation as typed, the gas's known quantities, or a `UnitConversion`.
    public let key: String
    public let value: String
    /// When it was saved or removed, in milliseconds since 1970.
    public var updated: Int64
    /// A removed one is kept for a time, so that another device does not bring it back.
    public var isDeleted: Bool

    /// What the account has for it, with whatever a newer app has added.
    var raw: [String: FirestoreValue] = [:]

    public var id: String { key }

    private enum CodingKeys: CodingKey { case key, value, updated, isDeleted }

    public init(key: String, value: String, at date: Date = .now, isDeleted: Bool = false) {
        self.key = key
        self.value = value
        updated = Int64((date.timeIntervalSince1970 * 1000).rounded())
        self.isDeleted = isDeleted
    }

    // MARK: Changing a list

    /// `list` with this one in place of any with the same key.
    public static func adding(_ result: SavedResult, to list: [SavedResult]) -> [SavedResult] {
        list.filter { $0.key != result.key } + [result]
    }

    public static func removing(_ key: String, from list: [SavedResult], at date: Date = .now) -> [SavedResult] {
        adding(SavedResult(key: key, value: "", at: date, isDeleted: true), to: list)
    }

    /// Those to show, in the order they were saved.
    public static func shown(_ list: [SavedResult]) -> [SavedResult] {
        list.filter { !$0.isDeleted }.sorted { ($0.updated, $0.key) < ($1.updated, $1.key) }
    }

    // MARK: The account's document

    init?(_ value: FirestoreValue, kind: Kind) {
        guard case .map(let raw) = value, !raw.isEmpty else { return nil }
        self.raw = raw
        updated = raw["updatedAt"]?.whole ?? 0
        isDeleted = raw["deleted"]?.flag ?? false
        if kind == .unitConversions {
            key = raw["inputValue"]?.number.map {
                UnitConversion(
                    category: raw["category"]?.text ?? "", from: raw["fromUnit"]?.text ?? "", to: raw["toUnit"]?.text ?? "", input: $0
                ).key
            } ?? ""
            self.value = raw["convertedValue"]?.number.map(PlainNumber.text) ?? ""
        } else {
            key = raw[kind.fields.key]?.text ?? ""
            self.value = raw[kind.fields.value]?.text ?? ""
        }
    }

    func document(_ kind: Kind) -> FirestoreValue {
        var fields = raw
        if kind == .unitConversions {
            if let conversion = UnitConversion(key: key) {
                fields["category"] = .string(conversion.category)
                fields["fromUnit"] = .string(conversion.from)
                fields["toUnit"] = .string(conversion.to)
                fields["inputValue"] = .double(conversion.input)
            }
            if let converted = Double(value) { fields["convertedValue"] = .double(converted) }
        } else if !key.isEmpty {
            fields[kind.fields.key] = .string(key)
            fields[kind.fields.value] = .string(value)
        }
        fields["updatedAt"] = .integer(updated)
        fields["deleted"] = .bool(isDeleted)
        return .map(fields)
    }

    // MARK: Merging

    static let mostKept = 200
    static let removalsKept: Int64 = 180 * 24 * 60 * 60 * 1000

    /// The newer of each, saved or removed, with the newest first.
    public static func merge(local: [SavedResult], cloud: [SavedResult], now: Date = .now) -> [SavedResult] {
        var byKey: [String: SavedResult] = [:]
        // One without a key is something this version cannot read, which is no reason to lose it.
        let unread = cloud.filter(\.key.isEmpty)
        for theirs in cloud where !theirs.key.isEmpty { byKey[theirs.key] = theirs }
        for mine in local where !mine.key.isEmpty {
            guard let theirs = byKey[mine.key] else {
                byKey[mine.key] = mine
                continue
            }
            guard mine.updated >= theirs.updated else { continue }
            var kept = mine
            if kept.raw.isEmpty { kept.raw = theirs.raw }
            byKey[mine.key] = kept
        }
        let all = (Array(byKey.values) + unread).sorted { ($1.updated, $0.key) < ($0.updated, $1.key) }
        let oldest = Int64(now.timeIntervalSince1970 * 1000) - removalsKept
        return Array(all.filter { !$0.isDeleted }.prefix(mostKept)) + all.filter { $0.isDeleted && $0.updated >= oldest }
    }

    static func differ(_ a: [SavedResult], _ b: [SavedResult]) -> Bool {
        func signs(_ list: [SavedResult]) -> [String] {
            list.map { "\($0.key)\u{1F}\($0.value)\u{1F}\($0.updated)\u{1F}\($0.isDeleted)" }.sorted()
        }
        return signs(a) != signs(b)
    }
}

/// A number as the apps write it to each other: with a point, and no more digits than it needs.
public enum PlainNumber {
    public static func text(_ value: Double) -> String {
        // "18", and not "18.0". Beyond 2^53 a double has no more whole numbers to give.
        value == value.rounded() && abs(value) < 9_007_199_254_740_992 ? String(Int64(value)) : String(value)
    }

    /// Without the digits that only come from calculating with doubles.
    public static func rounded(_ value: Double, digits: Int = 8) -> String {
        guard value.isFinite, value != 0 else { return text(value) }
        return text(Double(String(format: "%.\(digits)g", locale: Locale(identifier: "en_US_POSIX"), value)) ?? value)
    }
}

/// What a saved unit conversion is of.
public struct UnitConversion: Equatable, Sendable {
    public let category, from, to: String
    public let input: Double

    private static let separator: Character = "\u{1F}"

    public init(category: String, from: String, to: String, input: Double) {
        self.category = category
        self.from = from
        self.to = to
        self.input = input
    }

    public init?(key: String) {
        let parts = key.split(separator: Self.separator, omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 4, let input = Double(parts[3]) else { return nil }
        self.init(category: parts[0], from: parts[1], to: parts[2], input: input)
    }

    public var key: String { [category, from, to, PlainNumber.text(input)].joined(separator: String(Self.separator)) }
}

/// What a saved gas calculation is of, "P=1 atm, V=22.4 L, T=273 K": the quantity that is missing is the one it gives.
public struct GasSummary: Equatable, Sendable {
    public struct Known: Equatable, Sendable {
        public let quantity: GasLaw.Quantity
        /// As the user typed it.
        public let value: String
        public let unit: String

        public init(quantity: GasLaw.Quantity, value: String, unit: String) {
            self.quantity = quantity
            self.value = value
            self.unit = unit
        }
    }

    private static let symbols: [(GasLaw.Quantity, String)] = [(.pressure, "P"), (.volume, "V"), (.moles, "n"), (.temperature, "T")]

    public let known: [Known]

    public init(known: [Known]) { self.known = known }

    /// Leaves out what cannot be read.
    public init(key: String) {
        known = key.components(separatedBy: ", ").compactMap { part in
            let sides = part.split(separator: "=", maxSplits: 1).map(String.init)
            guard sides.count == 2, let quantity = Self.symbols.first(where: { $0.1 == sides[0] })?.0 else { return nil }
            let words = sides[1].split(separator: " ", maxSplits: 1).map(String.init)
            guard let value = words.first else { return nil }
            return Known(quantity: quantity, value: value, unit: words.count > 1 ? words[1] : "")
        }
    }

    public var key: String {
        Self.symbols.compactMap { quantity, symbol in
            known.first { $0.quantity == quantity }.map { "\(symbol)=\($0.value) \($0.unit)" }
        }
        .joined(separator: ", ")
    }

    /// The one that was calculated, or nil when more than one is missing.
    public var unknown: GasLaw.Quantity? {
        let missing = GasLaw.Quantity.allCases.filter { quantity in !known.contains { $0.quantity == quantity } }
        return missing.count == 1 ? missing[0] : nil
    }
}
