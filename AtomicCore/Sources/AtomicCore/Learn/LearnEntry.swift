import Foundation

public enum LearnSubject: String, CaseIterable, Identifiable, Sendable {
    // In the order they are listed, which is also the order of precedence for a post tagged with several.
    case introduction, chemistry, physics, mathematics, biology, water
    public var id: String { rawValue }
}

/// Easiest first.
public enum LearnLevel: String, CaseIterable, Sendable {
    case beginner, intermediate, advanced
}

/// One piece of a section.
public enum LearnBlock: Equatable, Sendable {
    case text(RichText)
    case list([RichText], isOrdered: Bool)
    /// Words set apart from the rest.
    case quote(RichText)
    case heading(String)
    case image(URL, caption: String?)
    case drawing(SVGDrawing, caption: String?)
    /// The first row is the header.
    case table([[RichText]])
    case orbitals(OrbitalDiagram)
    /// A question whose answer is shown when asked for.
    case check(question: String, answer: String)
    case quiz(LearnQuiz)
    /// Questions a guide suggests for Ask Atomic.
    case ask([String])
}

public struct OrbitalDiagram: Equatable, Sendable {
    public let symbol: String
    public let name: String
    /// "1s2 2s2 2p4".
    public let configuration: String
    public let note: String?
}

/// Multiple choice.
public struct LearnQuiz: Equatable, Sendable {
    public let question: RichText
    public let options: [RichText]
    /// The position of the right option.
    public let correct: Int
}

public struct LearnSection: Equatable, Sendable {
    public let title: String
    public let blocks: [LearnBlock]
}

/// A guide or an article: a post on the homepage. A guide has sections to step through.
public struct LearnEntry: Identifiable, Equatable, Sendable {
    public enum Kind: Sendable { case guide, article }

    public let id: String
    public let kind: Kind
    /// Of a guide.
    public let subject: LearnSubject?
    /// Of a guide, where its tags name one.
    public let topic: String?
    public let level: LearnLevel?
    public let title: String
    public let minutes: Int
    public let sections: [LearnSection]
    public let imageURL: URL?
    public let published: Date?

    public var isGuide: Bool { kind == .guide }

    /// Stands in for a missing picture: the first two letters of the title, "At".
    public var tile: String { LearnEntry.tile(for: title) }

    public static func tile(for title: String) -> String {
        let letters = title.drop { !$0.isLetter }.prefix { $0.isLetter }.prefix(2).lowercased()
        return letters.prefix(1).uppercased() + letters.dropFirst()
    }

    /// The number a guide gives itself in a series, "Guide 4 of 20", in its opening lines.
    var seriesNumber: Int? {
        (sections.first?.blocks.prefix(3) ?? []).lazy.compactMap { block -> Int? in
            guard case .text(let text) = block else { return nil }
            return LearnEntry.series.first(in: text.plain)?.groups[1].flatMap { Int($0) }
        }.first
    }

    private static let series = Pattern("\\bGuide\\s+([0-9]+)\\s+of\\s+[0-9]+")
}
