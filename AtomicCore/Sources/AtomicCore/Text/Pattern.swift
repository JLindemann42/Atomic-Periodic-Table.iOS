import Foundation

/// A regular expression ported from Kotlin.
///
/// Kotlin's `\d`, `\w`, `\s` and `\b` match ASCII only; ICU's, behind `NSRegularExpression`, match every
/// script. Patterns here therefore spell the classes out: `[0-9]`, never `\d`.
struct Pattern: @unchecked Sendable {
    // Immutable and documented as thread safe.
    private let regex: NSRegularExpression

    init(_ pattern: String, ignoringCase: Bool = false) {
        do {
            regex = try NSRegularExpression(pattern: pattern, options: ignoringCase ? [.caseInsensitive] : [])
        } catch {
            preconditionFailure("Bad pattern \(pattern): \(error)")
        }
    }

    struct Match {
        let range: Range<String.Index>
        /// The whole match, then each group; nil for a group that took no part.
        let groups: [String?]
    }

    func first(in text: String) -> Match? {
        regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)).flatMap { match($0, in: text) }
    }

    func all(in text: String) -> [Match] {
        regex.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap { match($0, in: text) }
    }

    func replacing(in text: String, with replacement: (Match) -> String) -> String {
        var out = ""
        var end = text.startIndex
        for match in all(in: text) {
            out += text[end..<match.range.lowerBound]
            out += replacement(match)
            end = match.range.upperBound
        }
        return out + text[end...]
    }

    func split(_ text: String) -> [String] {
        var parts: [String] = []
        var start = text.startIndex
        for match in all(in: text) {
            parts.append(String(text[start..<match.range.lowerBound]))
            start = match.range.upperBound
        }
        parts.append(String(text[start...]))
        return parts
    }

    private func match(_ result: NSTextCheckingResult, in text: String) -> Match? {
        guard let range = Range(result.range, in: text) else { return nil }
        let groups = (0..<result.numberOfRanges).map { index in
            Range(result.range(at: index), in: text).map { String(text[$0]) }
        }
        return Match(range: range, groups: groups)
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}

extension Character {
    var isASCIIDigit: Bool { ("0"..."9").contains(self) }
}
