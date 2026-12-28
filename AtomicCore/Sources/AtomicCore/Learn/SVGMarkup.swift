import Foundation

/// An illustration drawn in a post, ready to draw.
public struct SVGDrawing: Equatable, Sendable {
    public let markup: String
    /// Height to width.
    public let ratio: Double?
    /// What it shows, for VoiceOver.
    public let label: String?
}

/// Writes a drawing out again from a list of what a drawing may have, so that nothing in it can run or fetch. That
/// also puts back the capitals that HTML takes from SVG's names: `viewBox` arrives as `viewbox`.
enum SVGMarkup {
    private static func byLowercase(_ names: [String]) -> [String: String] {
        Dictionary(uniqueKeysWithValues: names.map { ($0.lowercased(), $0) })
    }

    private static let tags = byLowercase([
        "svg", "g", "defs", "title", "desc", "marker", "path", "rect", "circle", "ellipse", "line", "polyline",
        "polygon", "text", "tspan", "linearGradient", "radialGradient", "stop", "clipPath", "mask", "pattern",
        "symbol", "use",
    ])
    private static let shapes: Set<String> = ["rect", "path", "circle", "line", "text", "polyline", "polygon", "ellipse"]
    private static let textTags: Set<String> = ["text", "tspan", "title", "desc"]
    private static let attributeNames = byLowercase([
        "viewBox", "preserveAspectRatio", "refX", "refY", "markerWidth", "markerHeight", "markerUnits",
        "gradientUnits", "gradientTransform", "spreadMethod", "patternUnits", "patternContentUnits",
        "patternTransform", "clipPathUnits", "maskUnits", "maskContentUnits", "textLength", "lengthAdjust",
        "startOffset", "stdDeviation", "pathLength",
    ])
    private static let outsideURL = Pattern(#"url\(\s*['"]?(?!#)"#, ignoringCase: true)
    private static let separator = Pattern("[ \t\r\n,]+")

    static func drawing(_ svg: HTMLElement) -> SVGDrawing? {
        guard svg.descendants.contains(where: { shapes.contains($0.name) }) else { return nil }
        let numbers = separator.split((svg["viewbox"] ?? "").trimmed).compactMap(Double.init)
        let box = numbers.count == 4 && numbers[2] > 0 && numbers[3] > 0 ? numbers : nil
        var markup = ""
        write(svg, isRoot: true, into: &markup)
        let label = [svg["aria-label"], svg.first("title")?.text].compactMap { $0?.trimmed }.first { !$0.isEmpty }
        return SVGDrawing(markup: markup, ratio: box.map { $0[3] / $0[2] }, label: label)
    }

    private static func write(_ element: HTMLElement, isRoot: Bool, into out: inout String) {
        guard let name = tags[element.name] else { return }
        out += "<\(name)"
        // Sized by its view box, so that it keeps its proportions at any width.
        if isRoot { out += #" xmlns="http://www.w3.org/2000/svg" width="100%" height="100%""# }
        for (key, value) in element.attributes where isSafe(key, value) {
            if isRoot, ["width", "height", "style"].contains(key) { continue }
            out += " \(attributeNames[key] ?? key)=\"\(escape(value))\""
        }
        out += ">"
        for node in element.nodes {
            switch node {
            case .element(let child): write(child, isRoot: false, into: &out)
            case .text(let text): if textTags.contains(name) { out += escape(text) }
            }
        }
        out += "</\(name)>"
    }

    private static let name = Pattern("^[a-z][a-z0-9:_.-]*$")

    private static func isSafe(_ key: String, _ value: String) -> Bool {
        if name.first(in: key) == nil || key.hasPrefix("on") { return false }
        if key == "href" || key == "xlink:href" { return value.hasPrefix("#") }
        if key.hasPrefix("xmlns") || ["class", "role", "tabindex"].contains(key) { return false }
        return outsideURL.first(in: value) == nil && !value.lowercased().contains("javascript:")
    }

    private static func escape(_ text: String) -> String {
        text.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
    }
}
