import Foundation

/// A value of a Firestore document as its REST interface writes it: an object with the type for its only key. What a
/// newer version of another app has added must survive being read and written here, so no type is left out.
public enum FirestoreValue: Equatable, Sendable {
    case null
    case bool(Bool)
    case integer(Int64)
    case double(Double)
    case string(String)
    case timestamp(String)
    case bytes(String)
    case reference(String)
    case place(latitude: Double, longitude: Double)
    case array([FirestoreValue])
    case map([String: FirestoreValue])

    static func moment(_ date: Date) -> FirestoreValue {
        .timestamp(date.formatted(Date.ISO8601FormatStyle(includingFractionalSeconds: true)))
    }

    // MARK: Reading

    public subscript(key: String) -> FirestoreValue? { fields[key] }

    /// Empty for anything but a map.
    var fields: [String: FirestoreValue] { if case .map(let fields) = self { fields } else { [:] } }

    /// Empty for anything but an array.
    var items: [FirestoreValue] { if case .array(let items) = self { items } else { [] } }

    var text: String? { if case .string(let text) = self { text } else { nil } }

    var flag: Bool? { if case .bool(let flag) = self { flag } else { nil } }

    /// A whole number, also when another platform wrote it as a double.
    var whole: Int64? {
        switch self {
        case .integer(let value): value
        case .double(let value): Int64(exactly: value.rounded(.towardZero))
        default: nil
        }
    }

    /// A whole number that fits the other platforms' 32 bits and is not negative. Adding to it cannot overflow.
    var count: Int? { whole.map { Int(min(max($0, 0), Int64(Int32.max))) } }

    /// A number, also when it is whole: a double without decimals can come back as an integer.
    var number: Double? {
        switch self {
        case .integer(let value): Double(value)
        case .double(let value): value
        default: nil
        }
    }

    /// A time as a timestamp or in milliseconds since 1970.
    var date: Date? {
        if case .timestamp(let text) = self { return FirestoreValue.date(text) }
        return number.map { Date(timeIntervalSince1970: $0 / 1000) }
    }

    /// Firestore gives up to nine decimals of a second, and leaves them out when there are none.
    static func date(_ text: String) -> Date? {
        let whole = text.replacingOccurrences(of: #"\.\d+"#, with: "", options: .regularExpression)
        return try? Date(whole, strategy: .iso8601)
    }
}

extension FirestoreValue: Codable {
    private enum Key: String, CodingKey {
        case nullValue, booleanValue, integerValue, doubleValue, stringValue, timestampValue, bytesValue, referenceValue
        case geoPointValue, arrayValue, mapValue
    }

    private struct Place: Codable { var latitude, longitude: Double? }
    private struct List: Codable { var values: [FirestoreValue]? }
    private struct Map: Codable { var fields: [String: FirestoreValue]? }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: Key.self)
        guard let key = values.allKeys.first else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "No known type"))
        }
        func read<Value: Decodable>(_ type: Value.Type = Value.self) throws -> Value { try values.decode(type, forKey: key) }
        switch key {
        case .nullValue: self = .null
        case .booleanValue: self = .bool(try read())
        case .integerValue:
            // Written as a string, because JSON's numbers do not hold 64 bits.
            if let number = try? read(Int64.self) {
                self = .integer(number)
            } else if let number = Int64(try read(String.self)) {
                self = .integer(number)
            } else {
                throw DecodingError.dataCorruptedError(forKey: key, in: values, debugDescription: "Not a whole number")
            }
        case .doubleValue:
            if let number = try? read(Double.self) { self = .double(number) } else { self = .double(Double(try read(String.self)) ?? .nan) }
        case .stringValue: self = .string(try read())
        case .timestampValue: self = .timestamp(try read(String.self))
        case .bytesValue: self = .bytes(try read())
        case .referenceValue: self = .reference(try read())
        case .geoPointValue:
            let place: Place = try read()
            self = .place(latitude: place.latitude ?? 0, longitude: place.longitude ?? 0)
        case .arrayValue: self = .array(try read(List.self).values ?? [])
        case .mapValue: self = .map(try read(Map.self).fields ?? [:])
        }
    }

    public func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: Key.self)
        switch self {
        case .null: try values.encodeNil(forKey: .nullValue)
        case .bool(let value): try values.encode(value, forKey: .booleanValue)
        case .integer(let value): try values.encode(String(value), forKey: .integerValue)
        case .double(let value):
            if value.isFinite {
                try values.encode(value, forKey: .doubleValue)
            } else {
                try values.encode(value.isNaN ? "NaN" : value > 0 ? "Infinity" : "-Infinity", forKey: .doubleValue)
            }
        case .string(let value): try values.encode(value, forKey: .stringValue)
        case .timestamp(let value): try values.encode(value, forKey: .timestampValue)
        case .bytes(let value): try values.encode(value, forKey: .bytesValue)
        case .reference(let value): try values.encode(value, forKey: .referenceValue)
        case .place(let latitude, let longitude):
            try values.encode(Place(latitude: latitude, longitude: longitude), forKey: .geoPointValue)
        case .array(let items): try values.encode(List(values: items), forKey: .arrayValue)
        case .map(let fields): try values.encode(Map(fields: fields), forKey: .mapValue)
        }
    }
}

/// A document as it is read, with the time that tells whether another device has written it since.
public struct FirestoreDocument: Decodable, Equatable, Sendable {
    public let fields: [String: FirestoreValue]
    public let updateTime: String?

    private enum Key: CodingKey { case fields, updateTime }

    init(fields: [String: FirestoreValue] = [:], updateTime: String? = nil) {
        self.fields = fields
        self.updateTime = updateTime
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: Key.self)
        // A document without fields comes without the key.
        fields = try values.decodeIfPresent([String: FirestoreValue].self, forKey: .fields) ?? [:]
        updateTime = try values.decodeIfPresent(String.self, forKey: .updateTime)
    }
}
