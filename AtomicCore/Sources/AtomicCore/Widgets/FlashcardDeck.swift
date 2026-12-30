import Foundation

/// The cards of the Flashcards widget: one at a time, the same on every widget. Some are made ahead, because reading the
/// elements takes longer than a tap should.
///
/// They count as a quiz in the chat does: XP with the user's bonus, no lives lost and no time limit. As in the games, a day
/// with an answer counts for the streak. The rules are Android's.
public struct FlashcardDeck: Codable, Equatable, Sendable {
    /// What answering a card gave, for the app to count when it is next open.
    public struct Answer: Codable, Equatable, Sendable {
        public let card: Int
        public let xp: Int
        public let date: Date
    }

    /// The games whose answers fit on a button: names, symbols and small numbers.
    static let games = [
        "element_symbols", "element_names", "atomic_number", "element_classifications", "odd_one_out_series", "periodic_period",
        "periodic_group", "valence_electrons",
    ]
    /// How many cards are made at a time.
    public static let size = 12

    /// What the cards are written in.
    public let language: String
    /// The first is the one shown.
    public private(set) var cards: [QuizQuestion]
    /// Of the card shown. It tells it from the one before, so that a late tap does not count for the next card.
    public private(set) var number: Int
    /// The option that was tapped, or nil while the card is unanswered.
    public private(set) var picked: Int?
    public private(set) var gainedXP = 0
    public private(set) var answers: [Answer] = []

    /// - Parameter previous: the deck that these cards take over from.
    public init(_ cards: [QuizQuestion], language: String, after previous: FlashcardDeck?, counted: Int) {
        self.cards = cards
        self.language = language
        number = max(previous?.number ?? 0, counted) + 1
        answers = previous?.answers.filter { $0.card > counted } ?? []
    }

    public var card: QuizQuestion? { cards.first }
    public var isAnswered: Bool { picked != nil }
    public var isRight: Bool { picked.map { card?.options[$0] == card?.answer } ?? false }

    /// Does nothing when `card` is not the one shown, or was answered already.
    public mutating func answer(card: Int, option: Int, bonus: Int, at now: Date = .now) {
        guard card == number, !isAnswered, let shown = self.card, shown.options.indices.contains(option) else { return }
        picked = option
        gainedXP = isRight ? XPBonus.adding(bonus, to: shown.baseXP) : 0
        answers.append(Answer(card: card, xp: gainedXP, date: now))
    }

    /// Goes on from `card`, once it is answered. The deck may be empty after it.
    public mutating func next(after card: Int) {
        guard card == number, isAnswered else { return }
        cards.removeFirst()
        number += 1
        picked = nil
        gainedXP = 0
    }

    /// The same card for someone who has not played it.
    public var unanswered: FlashcardDeck {
        var deck = self
        deck.picked = nil
        deck.gainedXP = 0
        return deck
    }

    /// Cards from the games that the user has unlocked, as evenly from each as it goes.
    public static func cards<Random>(
        _ maker: QuizMaker<Random>, level: Int, tier: Tier, count: Int = size
    ) -> [QuizQuestion] {
        var maker = maker
        let games = GameCatalog.unlocked(level: level, tier: tier).map(\.key).filter(Self.games.contains)
        guard !games.isEmpty else { return [] }
        let each = (count + games.count - 1) / games.count
        let cards = games.flatMap { maker.questions($0, count: each) }
        return Array(cards.shuffled(using: &maker.random).prefix(count))
    }
}

extension ElementTable {
    /// The elements as the widgets have them: only their names, symbols and numbers. The whole data is too large for a widget.
    public init(_ content: DailyContent) {
        self.init(content.elements.enumerated().compactMap { index, element in
            Element(
                key: element.key, fields: ["element": .string(element.name)],
                english: ["element_atomic_number": .number(Double(index + 1)), "short": .string(element.symbol)]
            )
        })
    }
}

/// What the widgets know of the user, as the app last left it. They run in a process that cannot read what the app keeps.
public struct WidgetSnapshot: Codable, Equatable, Sendable {
    public struct Guide: Codable, Equatable, Identifiable, Sendable {
        public let id: String
        public let title: String
        public let minutes: Int
        /// How far it is read.
        public let percent: Int

        public init(id: String, title: String, minutes: Int, percent: Int) {
            self.id = id
            self.title = title
            self.minutes = minutes
            self.percent = percent
        }
    }

    public let progress: PlayerProgress
    public let tier: Tier
    /// The last card whose answer is in `progress`.
    public let counted: Int
    /// What to read next.
    public let guides: [Guide]

    public init(progress: PlayerProgress = PlayerProgress(), tier: Tier = .free, counted: Int = 0, guides: [Guide] = []) {
        self.progress = progress
        self.tier = tier
        self.counted = counted
        self.guides = guides
    }

    /// The answers that the app has not counted yet.
    public func uncounted(_ deck: FlashcardDeck?) -> [FlashcardDeck.Answer] { deck?.answers.filter { $0.card > counted } ?? [] }

    /// With those answers.
    public func progress(with deck: FlashcardDeck?) -> PlayerProgress {
        var progress = progress
        for answer in uncounted(deck) { progress.take(answer) }
        return progress
    }
}
