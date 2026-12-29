import Foundation

public struct ChatMessage: Codable, Identifiable, Equatable, Sendable {
    /// The other apps give theirs other forms, so it is any text.
    public let id: String
    public let text: String
    public let isFromUser: Bool
    public var actions: [ChatAction] = []
    /// Nil in what older versions have kept.
    public var date: Date?
    /// Nil until they have been drawn.
    public var cards: [ChatCard]?
    /// The cards by the engine's code for them, which is how the account keeps them. `Assistant.draw` makes the cards of it.
    public var cardCode: String?
    public var tiles: [ChatTile]?
    public var quiz: ChatQuiz?
    /// What the user answered to the quiz's question.
    public var pick: String?

    public init(
        id: String = UUID().uuidString, _ text: String, isFromUser: Bool, date: Date = .now, actions: [ChatAction] = [],
        cardCode: String? = nil
    ) {
        self.id = id
        self.text = text
        self.isFromUser = isFromUser
        self.date = date
        self.actions = actions
        self.cardCode = cardCode
    }

    public init(_ reply: AssistantReply) {
        self.init(reply.text, isFromUser: false, actions: reply.actions, cardCode: reply.cardCode)
        cards = reply.cards
        tiles = reply.tiles
        quiz = reply.quiz
    }

    /// Whether this is a quiz question that waits for an answer.
    public var isAsking: Bool { quiz?.question != nil && pick == nil }

    /// The text cut where its tiles and cards stand, in the order it is read.
    public var pieces: [ChatPiece] {
        let units = text.utf16
        func place(_ at: Int?) -> Int { min(max(at ?? units.count, 0), units.count) }
        func cut(_ start: Int, _ end: Int) -> String {
            let range = units.index(units.startIndex, offsetBy: start)..<units.index(units.startIndex, offsetBy: end)
            return String(text[range]).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        let cards = self.cards ?? []
        let tiles = (self.tiles ?? []).filter { $0.at != nil }
        var pieces: [ChatPiece] = []
        var start = 0
        for end in Set(cards.map { place($0.at) } + tiles.map { place($0.at) }).sorted() {
            pieces.append(ChatPiece(
                text: cut(start, end), tiles: tiles.filter { place($0.at) == end }, cards: cards.filter { place($0.at) == end }
            ))
            start = end
        }
        let rest = cut(start, units.count)
        if !rest.isEmpty || pieces.isEmpty { pieces.append(ChatPiece(text: rest, tiles: [], cards: [])) }
        return pieces
    }
}

/// A stretch of an answer, and what stands after it.
public struct ChatPiece: Equatable, Sendable {
    public let text: String
    public let tiles: [ChatTile]
    /// Side by side when there are several.
    public let cards: [ChatCard]
}

/// A conversation that is kept.
public struct ChatSession: Codable, Identifiable, Equatable, Sendable {
    public let id: String
    public var date: Date
    public var language: String?
    public var messages: [ChatMessage]

    public init(id: String = UUID().uuidString, date: Date = .now, language: String? = nil, messages: [ChatMessage] = []) {
        self.id = id
        self.date = date
        self.language = language
        self.messages = messages
    }

    /// The first question, at most 40 characters of it, or nil when nothing was asked.
    public var title: String? {
        guard let first = messages.first(where: \.isFromUser)?.text else { return nil }
        return first.count > 40 ? "\(first.prefix(37))..." : first
    }
}

/// The messages that have been sent today, which the free tier and PRO have a limit on.
public struct MessageAllowance: Codable, Equatable, Sendable {
    private var day: Date?
    private var count = 0

    public init() {}

    /// Nil for no limit.
    public static func limit(_ tier: Tier) -> Int? {
        switch tier {
        case .free: 16
        case .pro: 64
        case .proPlus: nil
        }
    }

    /// Nil for no limit.
    public func left(_ tier: Tier, at now: Date = .now, calendar: Calendar = .current) -> Int? {
        MessageAllowance.limit(tier).map { max(0, $0 - sent(at: now, calendar)) }
    }

    /// A day starts at midnight where the user is.
    public mutating func count(at now: Date = .now, calendar: Calendar = .current) {
        count = sent(at: now, calendar) + 1
        day = calendar.startOfDay(for: now)
    }

    private func sent(at now: Date, _ calendar: Calendar) -> Int { day == calendar.startOfDay(for: now) ? count : 0 }
}
