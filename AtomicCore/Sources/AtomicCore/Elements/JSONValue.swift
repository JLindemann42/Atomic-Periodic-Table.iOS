/// A value in the shared element files, which mix strings, whole numbers, small objects and null.
enum JSONValue: Decodable, Equatable, Sendable {
    case string(String)
    case number(Double)
    case object([String: JSONValue])
    case null

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let value = try? container.decode(String.self) {
            self = .string(value)
        } else if container.decodeNil() {
            self = .null
        } else if let value = try? container.decode(Double.self) {
            self = .number(value)
        } else {
            self = .object(try container.decode([String: JSONValue].self))
        }
    }

    /// The text to show, or nil for null, an object, or one of the data's ways of writing "no value".
    var text: String? {
        switch self {
        case .string(let value): Placeholder.isMissing(value) ? nil : value.trimmed
        case .number(let value): value == value.rounded() ? String(Int(value)) : String(value)
        case .object, .null: nil
        }
    }

    subscript(key: String) -> JSONValue? {
        if case .object(let values) = self { values[key] } else { nil }
    }
}

/// How the data writes that it has no figure. Port of `ValueParser.isNullToken`.
enum Placeholder {
    /// "na" is not one of them: it is sodium's symbol.
    private static let tokens: Set<String> = ["", "-", "--", "---", "n/a", "none", "null", "?", "???", "unknown"]

    /// True also for a placeholder that kept its unit, as in "--- (pm)".
    static func isMissing(_ raw: String) -> Bool {
        let value = raw.trimmed
        if tokens.contains(value.lowercased()) { return true }
        guard value.hasPrefix("---") else { return false }
        let rest = String(value.dropFirst(3)).trimmed
        return rest.isEmpty || rest.hasPrefix("(") || rest.first?.isLetter == true
    }
}
