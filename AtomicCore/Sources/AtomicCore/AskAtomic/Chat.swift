import Foundation

public struct ChatMessage: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID
    public let text: String
    public let isFromUser: Bool
    public var actions: [ChatAction] = []
    public var card: ChatCard?
    public var tile: ChatTile?
    public var quiz: ChatQuiz?
    /// What the user answered to the quiz's question.
    public var pick: String?

    public init(_ text: String, isFromUser: Bool, actions: [ChatAction] = []) {
        id = UUID()
        self.text = text
        self.isFromUser = isFromUser
        self.actions = actions
    }

    public init(_ reply: AssistantReply) {
        self.init(reply.text, isFromUser: false, actions: reply.actions)
        card = reply.card
        tile = reply.tile
        quiz = reply.quiz
    }

    /// Whether this is a quiz question that waits for an answer.
    public var isAsking: Bool { quiz?.question != nil && pick == nil }
}

/// A conversation that is kept.
public struct ChatSession: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID
    public var date: Date
    public var language: String?
    public var messages: [ChatMessage]

    public init(id: UUID = UUID(), date: Date = .now, language: String? = nil, messages: [ChatMessage] = []) {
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
