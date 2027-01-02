import Foundation

/// A text from Localizable.xcstrings, which `tools/port/strings.mjs` generates from Android's strings. The key must
/// be written as a literal somewhere, because that is how the script knows which texts the app needs.
func L(_ key: String) -> String {
    Bundle.main.localizedString(forKey: key, value: nil, table: nil)
}

/// The same without the colon that many of Android's labels end in.
func label(_ key: String) -> String {
    let text = L(key).trimmingCharacters(in: .whitespaces)
    return text.hasSuffix(":") || text.hasSuffix("：") ? String(text.dropLast()) : text
}

/// A text that depends on a number: "1 guide", "2 guides".
func plural(_ key: String, _ count: Int) -> String { String.localizedStringWithFormat(L(key), count) }

/// A text with places for values: "Level %ld".
func L(_ key: String, _ values: CVarArg...) -> String { String(format: L(key), locale: .current, arguments: values) }

enum Number {
    /// Reads what a decimal keyboard gives in any region: "2,5" as well as "2.5".
    static func parse(_ text: String) -> Double? {
        Double(text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: "."))
    }

    /// Up to eight significant digits, in scientific notation when very large or small.
    static func format(_ value: Double) -> String {
        let size = abs(value)
        if size != 0, size < 1e-4 || size >= 1e12 {
            return value.formatted(.number.notation(.scientific).precision(.significantDigits(1...8)))
        }
        return value.formatted(.number.precision(.significantDigits(1...8)))
    }

    /// At most this many decimals, for a mass.
    static func decimals(_ value: Double, _ count: Int) -> String {
        value.formatted(.number.precision(.fractionLength(0...count)))
    }
}
