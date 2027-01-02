import Foundation

/// An answer's light markdown: headings, lists, tips, and bold, italic and code within a line.
public struct ChatText: Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        case paragraph, heading, bullet, tip
        case numbered(String)
        case gap
    }

    public struct Line: Equatable, Sendable {
        public let kind: Kind
        public let text: RichText
    }

    public let lines: [Line]

    public init(_ source: String) {
        lines = source.split(separator: "\n", omittingEmptySubsequences: false).map { line in
            let line = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.isEmpty { return Line(kind: .gap, text: RichText()) }
            if let match = Self.heading.first(in: line) { return Line(kind: .heading, text: Self.inline(line[match.range.upperBound...])) }
            if let match = Self.bullet.first(in: line) { return Line(kind: .bullet, text: Self.inline(line[match.range.upperBound...])) }
            if let match = Self.numbered.first(in: line), let number = match.groups[1] {
                return Line(kind: .numbered(number), text: Self.inline(line[match.range.upperBound...]))
            }
            return Line(kind: line.hasPrefix("💡") ? .tip : .paragraph, text: Self.inline(line[...]))
        }
    }

    /// The words alone, for sharing and for VoiceOver.
    public var plain: String { lines.map(\.text.plain).joined(separator: "\n") }

    // Android's patterns.
    private static let heading = Pattern("^#{2,3}\\s+")
    private static let bullet = Pattern("^[•\\-*]\\s+")
    private static let numbered = Pattern("^([0-9]{1,2})[.)]\\s+")
    private static let styled = Pattern("\\*\\*(.+?)\\*\\*|`([^`]+)`|(?<![*A-Za-z0-9_])\\*(?![\\s*])([^*]+?)\\*(?![*A-Za-z0-9_])")

    private static func inline(_ line: Substring) -> RichText {
        // "4f^14" as on the element page, and formulas as in the tools.
        let line = ElementFormat.formulas(in: String(line))
        var text = RichText()
        var end = line.startIndex
        for match in styled.all(in: line) {
            text.append(String(line[end..<match.range.lowerBound]), RichText.Style())
            var style = RichText.Style()
            style.bold = match.groups[1] != nil
            style.code = match.groups[2] != nil
            style.italic = match.groups[3] != nil
            text.append(match.groups[1] ?? match.groups[2] ?? match.groups[3] ?? "", style)
            end = match.range.upperBound
        }
        text.append(String(line[end...]), RichText.Style())
        return text
    }
}
