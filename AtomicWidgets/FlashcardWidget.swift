import AppIntents
import AtomicCore
import SwiftUI
import WidgetKit

/// The card that every Flashcards widget shows.
enum CardTable {
    /// A tap and the drawing of a widget can come at the same time.
    private static let lock = NSLock()

    /// Nil when no card can be made.
    static func deck() -> FlashcardDeck? { lock.withLock(kept) }

    /// Answers the card with that number, or goes on from it when there is no `option`.
    static func play(card: Int, option: Int?) {
        lock.withLock {
            guard var deck = kept() else { return }
            if let option {
                let snapshot = WidgetStore.snapshot ?? WidgetSnapshot()
                let bonus = XPBonus.percent(xp: snapshot.progress(with: deck).xp, tier: snapshot.tier)
                deck.answer(card: card, option: option, bonus: bonus)
            } else {
                deck.next(after: card)
            }
            WidgetStore.deck = deck
        }
    }

    /// The deck there is, or a new one when it is used up or in another language.
    private static func kept() -> FlashcardDeck? {
        let kept = WidgetStore.deck
        if let kept, kept.card != nil, kept.language == DailyProvider.language { return kept }
        guard let content = DailyProvider.content else { return nil }
        let snapshot = WidgetStore.snapshot ?? WidgetSnapshot()
        let maker = QuizMaker(
            table: ElementTable(content), difficulty: .easy, random: SystemRandomNumberGenerator()
        ) { key, values in String(format: L(key), arguments: values) }
        let cards = FlashcardDeck.cards(maker, level: snapshot.progress(with: kept).level, tier: snapshot.tier)
        guard !cards.isEmpty else { return nil }
        let deck = FlashcardDeck(cards, language: DailyProvider.language, after: kept, counted: snapshot.counted)
        WidgetStore.deck = deck
        return deck
    }
}

/// A tap on the card. The system draws the widget anew after it.
struct PlayCard: AppIntent {
    static let title: LocalizedStringResource = "flashcards_title"
    /// Not one for the Shortcuts app.
    static let isDiscoverable = false

    @Parameter(title: "flashcards_title") var card: Int
    @Parameter(title: "flashcards_title") var option: Int?

    init() {}

    init(card: Int, option: Int? = nil) {
        self.card = card
        self.option = option
    }

    func perform() async throws -> some IntentResult {
        CardTable.play(card: card, option: option)
        // An answer can have added a day to the streak.
        if option != nil { WidgetCenter.shared.reloadTimelines(ofKind: LearnWidget.kind) }
        return .result()
    }
}

struct FlashcardEntry: TimelineEntry {
    let date: Date
    let deck: FlashcardDeck?
    let streak: Int
}

struct FlashcardProvider: TimelineProvider {
    func placeholder(in context: Context) -> FlashcardEntry { FlashcardEntry(date: .now, deck: nil, streak: 0) }

    /// For the gallery without the answer, for someone who has not played the card.
    func getSnapshot(in context: Context, completion: @escaping (FlashcardEntry) -> Void) {
        let entry = Self.entries([.now])[0]
        completion(context.isPreview ? FlashcardEntry(date: entry.date, deck: entry.deck?.unanswered, streak: entry.streak) : entry)
    }

    /// The card stays, but the streak can end at a midnight.
    func getTimeline(in context: Context, completion: @escaping (Timeline<FlashcardEntry>) -> Void) {
        completion(Timeline(entries: Self.entries(DailyProvider.dates), policy: .atEnd))
    }

    private static func entries(_ dates: [Date]) -> [FlashcardEntry] {
        let deck = CardTable.deck()
        let progress = (WidgetStore.snapshot ?? WidgetSnapshot()).progress(with: deck)
        return dates.map { FlashcardEntry(date: $0, deck: deck, streak: progress.streak(at: $0)) }
    }
}

/// A flashcard that is played on the Home Screen: a tap on an option answers it, and the next tap brings another card.
struct FlashcardWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "Flashcards", provider: FlashcardProvider()) { entry in
            FlashcardWidgetView(entry: entry)
                .padding(PlayStyle.padding)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .widgetURL(WidgetLink.games.url)
                .containerBackground(PlayStyle.background, for: .widget)
        }
        .configurationDisplayName(L("flashcards_title"))
        .description(L("widget_flashcards_description"))
        // A small one has no room for a question and four buttons.
        .supportedFamilies([.systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

private struct FlashcardWidgetView: View {
    let entry: FlashcardEntry
    @Environment(\.widgetFamily) private var family

    /// The longest answer that has room beside three others.
    private static let short = 5

    var body: some View {
        if let deck = entry.deck, let card = deck.card {
            ViewThatFits(in: .vertical) {
                content(deck, card, hasFooter: true)
                content(deck, card, hasFooter: false)
            }
        } else {
            WidgetPill(text: L("flashcards_title"), icon: "ic_flashcards")
        }
    }

    private func content(_ deck: FlashcardDeck, _ card: QuizQuestion, hasFooter: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            header(deck, card, hasNext: !hasFooter && deck.isAnswered)
            Text(card.text)
                .font(family == .systemLarge ? .title2.bold() : .headline)
                .lineLimit(family == .systemLarge ? 5 : 2)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            options(deck, card)
            if hasFooter { footer(deck, card) }
        }
    }

    private func header(_ deck: FlashcardDeck, _ card: QuizQuestion, hasNext: Bool) -> some View {
        HStack(spacing: 6) {
            drawing("ic_flashcards", size: 16)
            Text(title(card)).font(.caption).lineLimit(1).minimumScaleFactor(0.8)
            Spacer(minLength: 4)
            if hasNext {
                Text(status(deck)).font(.caption.bold()).lineLimit(1).fixedSize()
                Button(intent: PlayCard(card: deck.number)) {
                    Text(L("widget_next_card")).font(.caption.bold()).foregroundStyle(Color.accentColor).lineLimit(1)
                }
                .buttonStyle(.plain)
            } else if entry.streak > 0 {
                HStack(spacing: 3) {
                    drawing("ic_streak", size: 14)
                    Text(plural("widget_streak_days", entry.streak)).font(.caption).lineLimit(1).fixedSize()
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func title(_ card: QuizQuestion) -> String {
        let game = GameCatalog.boxes.lazy.flatMap(\.categories).first { $0.key == card.category }
        return game.map { label($0.titleKey) } ?? L("flashcards_title")
    }

    // MARK: The answers

    /// In one row when they are as short as a symbol, and otherwise two by two.
    @ViewBuilder private func options(_ deck: FlashcardDeck, _ card: QuizQuestion) -> some View {
        if card.options.allSatisfy({ $0.count <= Self.short }) {
            row(card.options.indices, deck, card)
        } else {
            VStack(spacing: 6) {
                row(card.options.indices.prefix(2), deck, card)
                if card.options.count > 2 { row(card.options.indices.dropFirst(2), deck, card) }
            }
        }
    }

    private func row(_ options: Range<Int>, _ deck: FlashcardDeck, _ card: QuizQuestion) -> some View {
        HStack(spacing: 6) {
            ForEach(options, id: \.self) { option(card.options[$0], at: $0, deck, card) }
        }
    }

    /// The right option is marked whatever was picked, and the one picked when it was wrong. Once the card is answered they all
    /// lead on to the next.
    private func option(_ text: String, at index: Int, _ deck: FlashcardDeck, _ card: QuizQuestion) -> some View {
        let isRight = deck.isAnswered && text == card.answer
        let isWrong = deck.picked == index && !isRight
        let colour = isRight ? Color.adaptive(light: 0xB5EAB9, dark: 0x1E5C2A)
            : isWrong ? .adaptive(light: 0xFFCFC9, dark: 0x7A2622) : PlayStyle.button
        return Button(intent: PlayCard(card: deck.number, option: deck.isAnswered ? nil : index)) {
            HStack(spacing: 4) {
                if isRight || isWrong { Image(systemName: isRight ? "checkmark" : "xmark").imageScale(.small) }
                Text(text).lineLimit(family == .systemLarge ? 2 : 1).minimumScaleFactor(0.6)
            }
            .font(.subheadline.bold())
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity, minHeight: family == .systemLarge ? 56 : 28)
            .surface(colour, in: .rect(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(text)
        .accessibilityValue(isRight ? L("correct") : isWrong ? L("wrong") : "")
    }

    private func footer(_ deck: FlashcardDeck, _ card: QuizQuestion) -> some View {
        HStack(spacing: 8) {
            Text(status(deck))
                .font(.footnote)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, alignment: .leading)
            if deck.isAnswered {
                Button(intent: PlayCard(card: deck.number)) { WidgetPill(text: L("widget_next_card")) }.buttonStyle(.plain)
            } else {
                Link(destination: WidgetLink.game(card.category).url) { WidgetPill(text: L("widget_play_round")) }
            }
        }
    }

    private func status(_ deck: FlashcardDeck) -> String {
        if !deck.isAnswered { return L("widget_answer_here") }
        return deck.isRight ? "\(L("correct")) \(L("result_xp_gained", deck.gainedXP))" : L("wrong")
    }
}
