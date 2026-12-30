import Foundation

/// All the elements in one language, by atomic number.
public struct ElementTable: Sendable {
    public let elements: [Element]
    private let indexByKey: [String: Int]
    private let indexBySymbol: [String: Int]

    /// - Parameters:
    ///   - localized: `elements_{language}.json`, or nil to use the English file alone.
    ///   - english: `elements_en.json`, which also stands in for an element the translation lacks.
    public init(localized: Data?, english: Data) throws {
        typealias File = [String: [String: JSONValue]]
        let decoder = JSONDecoder()
        let englishFile = try decoder.decode(File.self, from: english)
        let localizedFile = try localized.map { try decoder.decode(File.self, from: $0) } ?? [:]
        self.init(englishFile.compactMap { key, fields in
            Element(key: key, fields: localizedFile[key] ?? fields, english: fields)
        })
    }

    init(_ unordered: [Element]) {
        elements = unordered.sorted { $0.number < $1.number }
        indexByKey = Dictionary(elements.enumerated().map { ($1.key, $0) }, uniquingKeysWith: { first, _ in first })
        indexBySymbol = Dictionary(elements.enumerated().map { ($1.symbol, $0) }, uniquingKeysWith: { first, _ in first })
    }

    public func element(key: String) -> Element? { indexByKey[key].map { elements[$0] } }

    public func element(symbol: String) -> Element? { indexBySymbol[symbol].map { elements[$0] } }

    public func element(number: Int) -> Element? { elements.first { $0.number == number } }

    public func neighbour(of element: Element, offset: Int) -> Element? { self.element(number: element.number + offset) }

    /// Elements matching what someone types: a name in either language, a symbol, or an atomic number. An exact
    /// symbol or number comes first, then names that start with the text, then names that contain it.
    public func search(_ query: String) -> [Element] {
        let typed = ElementTable.fold(query)
        guard !typed.isEmpty else { return elements }
        func rank(_ element: Element) -> Int? {
            if ElementTable.fold(element.symbol) == typed || String(element.number) == typed { return 0 }
            let names = [ElementTable.fold(element.name), ElementTable.fold(element.englishName)]
            if names.contains(where: { $0.hasPrefix(typed) }) { return 1 }
            return names.contains { $0.contains(typed) } ? 2 : nil
        }
        return elements
            .compactMap { element in rank(element).map { (element, $0) } }
            .sorted { ($0.1, $0.0.number) < ($1.1, $1.0.number) }
            .map(\.0)
    }

    /// Ignores case and Latin accents, so "jarn" finds Järn. Marks of other scripts are part of the spelling in
    /// Hindi and Urdu and stay.
    static func fold(_ text: String) -> String {
        var scalars = String.UnicodeScalarView()
        for scalar in text.trimmed.decomposedStringWithCanonicalMapping.unicodeScalars
        where !(0x0300...0x036F).contains(scalar.value) {
            scalars.append(scalar)
        }
        return String(scalars).lowercased()
    }
}
