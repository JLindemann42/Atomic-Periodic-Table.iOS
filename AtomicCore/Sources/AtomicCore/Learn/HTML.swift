/// An element of a small HTML tree, enough of one to read a WordPress post.
final class HTMLElement {
    enum Node {
        case element(HTMLElement)
        case text(String)
    }

    /// Lower case, as are the names of the attributes.
    let name: String
    let attributes: [(name: String, value: String)]
    fileprivate(set) var nodes: [Node] = []

    init(_ name: String, attributes: [(name: String, value: String)] = []) {
        self.name = name
        self.attributes = attributes
    }

    convenience init(_ name: String, nodes: [Node]) {
        self.init(name)
        self.nodes = nodes
    }

    subscript(attribute: String) -> String? { attributes.first { $0.name == attribute }?.value }

    var children: [HTMLElement] {
        nodes.compactMap { if case .element(let element) = $0 { element } else { nil } }
    }

    /// Every element inside, in the order of the document.
    var descendants: [HTMLElement] { children.flatMap { [$0] + $0.descendants } }

    func all(_ name: String) -> [HTMLElement] { descendants.filter { $0.name == name } }

    func first(_ name: String) -> HTMLElement? {
        for child in children {
            if child.name == name { return child }
            if let found = child.first(name) { return found }
        }
        return nil
    }

    /// What it reads as, with single spaces.
    var text: String {
        var words = ""
        collect(into: &words)
        return words.collapsed
    }

    private func collect(into words: inout String) {
        guard !HTML.unread.contains(name) else { return }
        for node in nodes {
            switch node {
            case .text(let text): words += text
            case .element(let element):
                let isApart = element.name == "br" || HTML.blocks.contains(element.name)
                if isApart { words += " " }
                element.collect(into: &words)
                if isApart { words += " " }
            }
        }
    }
}

/// Reads HTML into a tree the way a browser does where posts need it: void elements, elements that close each other,
/// entities, and scripts whose text is not markup. It is not a full HTML parser.
enum HTML {
    static let blocks: Set<String> = [
        "address", "article", "aside", "blockquote", "dd", "details", "div", "dl", "dt", "figcaption", "figure",
        "footer", "h1", "h2", "h3", "h4", "h5", "h6", "header", "hr", "li", "main", "nav", "ol", "p", "pre", "section",
        "summary", "table", "tbody", "td", "tfoot", "th", "thead", "tr", "ul",
    ]
    /// Elements whose text is not for reading.
    static let unread: Set<String> = ["script", "style", "iframe", "template", "noscript"]

    private static let void: Set<String> = [
        "area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta", "param", "source", "track", "wbr",
    ]
    private static let raw: Set<String> = ["script", "style", "iframe", "textarea", "noscript"]

    /// What an element closes when it opens, and where the search for it stops.
    private static func closes(_ name: String) -> (names: Set<String>, limits: Set<String>)? {
        switch name {
        case "li": (["li"], ["ul", "ol"])
        case "dt", "dd": (["dt", "dd"], ["dl"])
        case "td", "th": (["td", "th"], ["tr", "table"])
        case "tr": (["tr"], ["table"])
        case "tbody", "thead", "tfoot": (["tbody", "thead", "tfoot"], ["table"])
        default: blocks.contains(name) ? (["p"], ["table", "td", "th", "svg"]) : nil
        }
    }

    static func parse(_ html: String) -> HTMLElement {
        let source = Array(html.utf8)
        let root = HTMLElement("body")
        var open = [root]
        var i = 0

        func string(_ range: Range<Int>) -> String { String(decoding: source[range], as: UTF8.self) }
        func isSpace(_ byte: UInt8) -> Bool { byte == 0x20 || (0x09...0x0D).contains(byte) }
        func isLetter(_ byte: UInt8) -> Bool { (0x41...0x5A).contains(byte) || (0x61...0x7A).contains(byte) }
        func index(of text: String, from start: Int) -> Int? {
            let wanted = Array(text.utf8)
            guard start + wanted.count <= source.count else { return nil }
            return (start...(source.count - wanted.count)).first { at in
                wanted.indices.allSatisfy { source[at + $0] | (isLetter(source[at + $0]) ? 0x20 : 0) == wanted[$0] }
            }
        }
        func add(_ text: String) {
            if !text.isEmpty { open[open.count - 1].nodes.append(.text(decode(text))) }
        }

        while i < source.count {
            guard source[i] == UInt8(ascii: "<"), i + 1 < source.count else {
                let end = source[(i + 1)...].firstIndex(of: UInt8(ascii: "<")) ?? source.count
                add(string(i..<end))
                i = end
                continue
            }
            let next = source[i + 1]
            if next == UInt8(ascii: "!") || next == UInt8(ascii: "?") {
                let isComment = i + 3 < source.count && source[i + 2] == UInt8(ascii: "-") && source[i + 3] == UInt8(ascii: "-")
                if isComment {
                    i = index(of: "-->", from: i + 4).map { $0 + 3 } ?? source.count
                } else {
                    i = index(of: ">", from: i).map { $0 + 1 } ?? source.count
                }
            } else if next == UInt8(ascii: "/") {
                let end = index(of: ">", from: i) ?? source.count
                let name = string((i + 2)..<max(i + 2, end)).trimmed.lowercased()
                if let at = open.lastIndex(where: { $0.name == name }), at > 0 { open.removeSubrange(at...) }
                i = min(end + 1, source.count)
            } else if isLetter(next) {
                var at = i + 1
                while at < source.count, !isSpace(source[at]), source[at] != UInt8(ascii: ">"), source[at] != UInt8(ascii: "/") {
                    at += 1
                }
                let name = string((i + 1)..<at).lowercased()
                var attributes: [(name: String, value: String)] = []
                var isClosed = false
                while at < source.count, source[at] != UInt8(ascii: ">") {
                    if isSpace(source[at]) { at += 1; continue }
                    if source[at] == UInt8(ascii: "/") { isClosed = true; at += 1; continue }
                    isClosed = false
                    let start = at
                    while at < source.count, !isSpace(source[at]), source[at] != UInt8(ascii: "="),
                          source[at] != UInt8(ascii: ">"), source[at] != UInt8(ascii: "/") { at += 1 }
                    if at == start { at += 1; continue }
                    let key = string(start..<at).lowercased()
                    while at < source.count, isSpace(source[at]) { at += 1 }
                    guard at < source.count, source[at] == UInt8(ascii: "=") else {
                        attributes.append((key, ""))
                        continue
                    }
                    at += 1
                    while at < source.count, isSpace(source[at]) { at += 1 }
                    guard at < source.count else { break }
                    let quote = source[at]
                    if quote == UInt8(ascii: "\"") || quote == UInt8(ascii: "'") {
                        let end = source[(at + 1)...].firstIndex(of: quote) ?? source.count
                        attributes.append((key, decode(string((at + 1)..<end))))
                        at = min(end + 1, source.count)
                    } else {
                        let start = at
                        while at < source.count, !isSpace(source[at]), source[at] != UInt8(ascii: ">") { at += 1 }
                        attributes.append((key, decode(string(start..<at))))
                    }
                }
                i = min(at + 1, source.count)

                if let (names, limits) = closes(name) {
                    let from = (open.lastIndex { limits.contains($0.name) } ?? 0) + 1
                    if let at = open.indices.dropFirst(from).first(where: { names.contains(open[$0].name) }) {
                        open.removeSubrange(at...)
                    }
                }
                let element = HTMLElement(name, attributes: attributes)
                open[open.count - 1].nodes.append(.element(element))
                if raw.contains(name) {
                    let end = index(of: "</\(name)", from: i) ?? source.count
                    element.nodes = [.text(string(i..<end))]
                    i = index(of: ">", from: end).map { $0 + 1 } ?? source.count
                } else if !void.contains(name), !(isClosed && (name == "svg" || open.contains { $0.name == "svg" })) {
                    open.append(element)
                }
            } else {
                add("<")
                i += 1
            }
        }
        return root
    }

    // MARK: Entities

    private static let entities: [String: String] = [
        "amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "nbsp": "\u{A0}", "ndash": "–", "mdash": "—",
        "hellip": "…", "lsquo": "‘", "rsquo": "’", "ldquo": "“", "rdquo": "”", "laquo": "«", "raquo": "»",
        "times": "×", "divide": "÷", "minus": "−", "plusmn": "±", "middot": "·", "bull": "•", "deg": "°",
        "micro": "µ", "sup1": "¹", "sup2": "²", "sup3": "³", "frac12": "½", "frac14": "¼", "frac34": "¾",
        "rarr": "→", "larr": "←", "harr": "↔", "uarr": "↑", "darr": "↓", "ne": "≠", "le": "≤", "ge": "≥",
        "asymp": "≈", "infin": "∞", "radic": "√", "sum": "∑", "part": "∂", "copy": "©", "reg": "®", "trade": "™",
        "euro": "€", "pound": "£", "sect": "§", "alpha": "α", "beta": "β", "gamma": "γ", "delta": "δ", "Delta": "Δ",
        "epsilon": "ε", "theta": "θ", "lambda": "λ", "mu": "μ", "nu": "ν", "pi": "π", "rho": "ρ", "sigma": "σ",
        "Sigma": "Σ", "tau": "τ", "phi": "φ", "chi": "χ", "psi": "ψ", "omega": "ω", "Omega": "Ω", "eta": "η",
        "shy": "\u{AD}", "zwnj": "\u{200C}", "zwj": "\u{200D}", "thinsp": "\u{2009}", "ensp": "\u{2002}", "emsp": "\u{2003}",
        "aring": "å", "auml": "ä", "ouml": "ö", "uuml": "ü", "Aring": "Å", "Auml": "Ä", "Ouml": "Ö", "Uuml": "Ü",
        "eacute": "é", "egrave": "è", "szlig": "ß",
    ]
    private static let entity = Pattern("&(#[0-9]+|#[xX][0-9a-fA-F]+|[A-Za-z][A-Za-z0-9]*);")

    /// "Atomic 5.3.0 &#8211; AI" as "Atomic 5.3.0 – AI". One it does not know stays as it is written.
    static func decode(_ text: String) -> String {
        guard text.contains("&") else { return text }
        return entity.replacing(in: text) { match in
            let whole = String(text[match.range])
            guard let name = match.groups[1] else { return whole }
            guard name.hasPrefix("#") else { return entities[name] ?? whole }
            let digits = name.dropFirst()
            let code = digits.first == "x" || digits.first == "X" ? UInt32(digits.dropFirst(), radix: 16) : UInt32(digits)
            return code.flatMap(UnicodeScalar.init).map(String.init) ?? whole
        }
    }
}

extension Character {
    /// White space that HTML joins into one space. A no-break space is not.
    var isHTMLSpace: Bool { self == " " || self == "\n" || self == "\t" || self == "\r" || self == "\r\n" || self == "\u{0C}" }
}

extension String {
    /// Without space at the ends, and with runs of it made one.
    var collapsed: String { split(whereSeparator: \.isHTMLSpace).joined(separator: " ") }
}
