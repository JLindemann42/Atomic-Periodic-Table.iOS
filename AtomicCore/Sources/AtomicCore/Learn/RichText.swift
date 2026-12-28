import Foundation

/// Text with the emphasis, links and raised and lowered characters that a post can have.
public struct RichText: Equatable, Sendable {
    public enum Script: Sendable { case normal, superscript, subscripted }

    public struct Style: Equatable, Sendable {
        public var bold = false
        public var italic = false
        public var underline = false
        public var strikethrough = false
        public var code = false
        public var script = Script.normal
        public var link: URL?

        public init() {}
    }

    public struct Run: Equatable, Sendable {
        public var text: String
        public var style: Style
    }

    public private(set) var runs: [Run] = []

    public init(_ text: String = "") {
        if !text.isEmpty { runs = [Run(text: text, style: Style())] }
    }

    /// The text alone.
    public var plain: String { runs.map(\.text).joined() }

    public var isBlank: Bool { plain.allSatisfy(\.isWhitespace) }

    /// Without what `prefix` matches at its start, such as the "1. " of a question.
    func removing(prefix: Pattern) -> RichText {
        guard let first = runs.first, let match = prefix.first(in: first.text) else { return self }
        var copy = self
        copy.runs[0].text.removeSubrange(match.range)
        if copy.runs[0].text.isEmpty { copy.runs.removeFirst() }
        return copy
    }

    mutating func append(_ text: String, _ style: Style) {
        guard !text.isEmpty else { return }
        if runs.last?.style == style {
            runs[runs.count - 1].text += text
        } else {
            runs.append(Run(text: text, style: style))
        }
    }

    mutating func trimEnd() {
        while let last = runs.last {
            var text = last.text
            while text.last?.isHTMLSpace == true { text.removeLast() }
            if !text.isEmpty {
                runs[runs.count - 1].text = text
                return
            }
            runs.removeLast()
        }
    }
}

extension RichText {
    /// The text of an element. Tags other than the ones for text are looked through, and scripts are left out.
    init(_ element: HTMLElement, base: URL?) {
        self.init()
        var writer = Writer(base: base)
        writer.write(element, Style())
        writer.text.trimEnd()
        self = writer.text
    }

    private struct Writer {
        let base: URL?
        var text = RichText()

        private var isAtStart: Bool { text.runs.last?.text.last.map { $0 == "\n" } ?? true }

        mutating func breakLine() {
            guard !text.runs.isEmpty else { return }
            while let last = text.runs.last, last.text.last == " " {
                text.trimLastCharacter()
            }
            text.append("\n", text.runs.last?.style ?? Style())
        }

        mutating func write(_ element: HTMLElement, _ style: Style) {
            guard !HTML.unread.contains(element.name), element.name != "svg" else { return }
            for (index, node) in element.nodes.enumerated() {
                switch node {
                case .text(let raw): write(raw, style)
                case .element(let child):
                    if child.name == "br" {
                        breakLine()
                    } else if HTML.blocks.contains(child.name) {
                        if !isAtStart { breakLine() }
                        if child.name == "li" { text.append(marker(of: child, at: index, in: element), style) }
                        write(child, style)
                        if !isAtStart { breakLine() }
                    } else {
                        write(child, styled(style, by: child))
                    }
                }
            }
        }

        private func marker(of item: HTMLElement, at index: Int, in list: HTMLElement) -> String {
            guard list.name == "ol" else { return "• " }
            let number = (list.children.firstIndex { $0 === item } ?? 0) + 1
            return "\(number). "
        }

        private mutating func write(_ raw: String, _ style: Style) {
            var out = ""
            var wasSpace = isAtStart || text.runs.last?.text.last == " "
            for c in raw {
                if c.isHTMLSpace {
                    if !wasSpace { out.append(" ") }
                    wasSpace = true
                } else {
                    out.append(c)
                    wasSpace = false
                }
            }
            text.append(out, style)
        }

        private func styled(_ style: Style, by element: HTMLElement) -> Style {
            var style = style
            switch element.name {
            case "b", "strong": style.bold = true
            case "i", "em": style.italic = true
            case "u": style.underline = true
            case "s", "del", "strike": style.strikethrough = true
            case "code": style.code = true
            case "sup": style.script = .superscript
            case "sub": style.script = .subscripted
            case "a": style.link = element["href"].flatMap { RichText.webURL($0, base: base) }
            default: break
            }
            return style
        }
    }

    private mutating func trimLastCharacter() {
        guard !runs.isEmpty else { return }
        runs[runs.count - 1].text.removeLast()
        if runs[runs.count - 1].text.isEmpty { runs.removeLast() }
    }

    /// An address on the web, or nil for anything else, such as a script.
    static func webURL(_ address: String, base: URL?) -> URL? {
        guard let url = URL(string: address.trimmed, relativeTo: base)?.absoluteURL,
              let scheme = url.scheme?.lowercased(), scheme == "https" || scheme == "http" else { return nil }
        return url
    }
}
