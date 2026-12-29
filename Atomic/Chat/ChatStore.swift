import AtomicCore
import Foundation
import Observation

/// Where the chat is opened from, which decides what it suggests and which element "it" is.
struct ChatPlace: Equatable {
    /// By the shared data's name for it.
    var screen: String?
    /// By its key.
    var element: String?
}

extension ReferenceTable {
    var chatScreen: String {
        switch self {
        case .isotopes: "nuclides"
        case .indicators: "ph"
        case .electrochemical: "electrode"
        case .ionization: "ions"
        case .equations, .solubility, .poisson, .nuclides, .constants, .geology, .emission, .alloys: rawValue
        }
    }
}

extension Tool {
    var chatScreen: String {
        switch self {
        case .calculator: "molar_mass"
        case .units: "unit_converter"
        case .idealGas: "ideal_gas"
        case .balancer, .dictionary: rawValue
        }
    }
}

/// Ask Atomic's conversation, the ones before it, and how much is left of the day's messages.
@MainActor @Observable
final class ChatStore {
    private static let memoryKey = "chat.memory"
    private static let allowanceKey = "chat.allowance"
    /// A new question takes the place of the one before it, so a second tap could answer it unseen.
    private static let tapGuard: TimeInterval = 0.6

    var isShown = false
    /// Whether the chat is over the app, as on a phone, and not beside it.
    @ObservationIgnored var coversApp = false
    private(set) var session = ChatSession()
    /// The kept conversations, newest first.
    private(set) var history: [ChatSession] = []
    private(set) var suggestions: [String] = []
    private(set) var isAnswering = false
    private(set) var allowance: MessageAllowance = Saved.read(ChatStore.allowanceKey) ?? MessageAllowance()

    @ObservationIgnored private let entitlements: Entitlements
    @ObservationIgnored private let player: Player
    @ObservationIgnored private let assistant: Assistant
    /// Tells the account, which would otherwise bring a deleted conversation back.
    @ObservationIgnored var onDelete: (String) -> Void = { _ in }
    /// A conversation has gone on.
    @ObservationIgnored var onKeep: () -> Void = {}
    @ObservationIgnored private var hasOpened = false
    @ObservationIgnored private var hasResumed = false
    @ObservationIgnored private var hasReadHistory = false
    @ObservationIgnored private var answered = Date.distantPast

    var messages: [ChatMessage] { session.messages }

    /// Conversations are kept with PRO, as on Android.
    var keepsHistory: Bool { entitlements.hasPro }

    /// When the messages come back, as the clock writes it here.
    static var midnight: String { Calendar.current.startOfDay(for: .now).formatted(date: .omitted, time: .shortened) }

    /// What is left today of how many, or nil for no limit.
    var messagesLeft: (left: Int, limit: Int)? {
        guard let limit = MessageAllowance.limit(entitlements.tier), let left = allowance.left(entitlements.tier) else { return nil }
        return (left, limit)
    }

    init(entitlements: Entitlements, player: Player) {
        self.entitlements = entitlements
        self.player = player
        assistant = Assistant(language: AppModel.dataLanguage, memory: Saved.read(Self.memoryKey) ?? AssistantMemory()) { path in
            Bundle.main.resourceURL.flatMap { try? String(contentsOf: $0.appendingPathComponent(path), encoding: .utf8) }
        }
    }

    // MARK: Opening

    /// - Parameter question: asked at once, for a question that a screen suggests.
    func open(from place: ChatPlace = ChatPlace(), asking question: String? = nil) {
        isShown = true
        hasOpened = true
        Task {
            await readHistory()
            if messages.isEmpty { await greet() }
            // The questions belong to where the chat is opened, unless a quiz waits for an answer.
            if messages.last?.isAsking != true,
               let fitting = try? await assistant.open(screen: place.screen, element: place.element) { suggestions = fitting }
            if let question { await send(question) }
        }
    }

    /// iPadOS shows the column again after a restart, without anybody having opened it here.
    func openIfRestored() {
        if !hasOpened { open() }
    }

    /// Makes way for a screen that is opened from the chat.
    func leave() {
        if coversApp { isShown = false }
    }

    private func greet() async {
        guard let greeting = try? await assistant.greeting(), messages.isEmpty else { return }
        session.messages.append(ChatMessage(greeting, isFromUser: false))
    }

    func startNew() async {
        guard !isAnswering else { return }
        session = ChatSession()
        try? await assistant.reset()
        await greet()
        suggestions = (try? await assistant.suggestions()) ?? []
    }

    // MARK: Asking

    func send(_ text: String) async {
        let question = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty, !isAnswering else { return }
        let asking = messages.last?.isAsking == true ? messages.count - 1 : nil
        session.messages.append(ChatMessage(question, isFromUser: true))
        let tier = entitlements.tier
        guard allowance.left(tier) != 0 else {
            refuse()
            return
        }
        if let asking { session.messages[asking].pick = question }
        isAnswering = true
        defer { isAnswering = false }
        do {
            let bonus = XPBonus.percent(xp: player.progress.xp, tier: tier)
            let reply = try await assistant.ask(question, plan: Assistant.Plan(tier: tier, bonus: bonus))
            if MessageAllowance.limit(tier) != nil {
                allowance.count()
                Saved.write(allowance, Self.allowanceKey)
            }
            Saved.write(reply.memory, Self.memoryKey)
            if reply.gainedXP > 0 { player.update { $0.addXP(reply.gainedXP) } }
            var message = ChatMessage(reply)
            if let reason = reply.declined {
                let args = ["q": question, "lang": reply.language, "reason": reason]
                message.actions.append(ChatAction(label: L("ai_send_question"), target: "ReportQuestion", args: args))
            }
            session.messages.append(message)
            session.language = reply.language
            suggestions = reply.suggestions
            answered = .now
        } catch {
            // Costs no message.
            session.messages.append(ChatMessage(L("ai_no_data_right_now"), isFromUser: false))
        }
        keep()
    }

    /// An answer to the quiz question on the screen.
    func pick(_ option: String) async {
        guard Date.now.timeIntervalSince(answered) > Self.tapGuard else { return }
        await send(option)
    }

    private func refuse() {
        let text = L("ai_rate_limit_reached", messagesLeft?.limit ?? 0) + "\n"
            + L("ai_rate_limit_resets", Self.midnight)
        session.messages.append(
            ChatMessage(text, isFromUser: false, actions: [ChatAction(label: L("get_pro"), target: "ProPage")])
        )
    }

    // MARK: History

    /// The last conversation goes on when the app is opened again.
    private func readHistory() async {
        await loadHistory()
        guard !hasResumed else { return }
        hasResumed = true
        if keepsHistory, messages.isEmpty, let latest = history.first { await resume(latest) }
    }

    private func loadHistory() async {
        guard !hasReadHistory, keepsHistory else { return }
        hasReadHistory = true
        let kept = await Task.detached(priority: .userInitiated) { ChatFiles.read() }.value
        // One can have been added while they were read.
        history += kept.filter { old in !history.contains { $0.id == old.id } }
    }

    func resume(_ earlier: ChatSession) async {
        guard !isAnswering else { return }
        session = earlier
        // What the quiz was about is not kept, so its question can no longer be answered.
        if messages.last?.isAsking == true { session.messages[messages.count - 1].pick = "" }
        try? await assistant.reset(language: earlier.language)
        suggestions = (try? await assistant.suggestions()) ?? []
        await drawCards()
    }

    /// A conversation from another device says what its charts are of, and they are drawn here.
    private func drawCards() async {
        let id = session.id
        for message in session.messages {
            guard message.cards == nil, let code = message.cardCode,
                  let cards = try? await assistant.draw(code, language: session.language) else { continue }
            guard session.id == id, let index = session.messages.firstIndex(where: { $0.id == message.id }) else { return }
            session.messages[index].cards = cards
        }
    }

    func delete(_ earlier: ChatSession) async {
        history.removeAll { $0.id == earlier.id }
        ChatFiles.delete(earlier.id)
        onDelete(earlier.id)
        if session.id == earlier.id { await startNew() }
    }

    private func keep() {
        guard keepsHistory else { return }
        session.date = .now
        history.removeAll { $0.id == session.id }
        history.insert(session, at: 0)
        ChatFiles.write(session)
        onKeep()
    }

    // MARK: The account

    /// The conversations as an account keeps them.
    func records() async -> [ChatRecord] {
        await loadHistory()
        return history.compactMap(ChatRecord.init)
    }

    /// The study coach's cards.
    var study: [String: StudyCard] { (Saved.read(Self.memoryKey) ?? AssistantMemory()).study }

    /// Takes over what a sync has brought from other devices.
    func take(_ merged: AccountData) async {
        var memory: AssistantMemory = Saved.read(Self.memoryKey) ?? AssistantMemory()
        let before = memory
        memory.take(merged)
        if memory != before {
            Saved.write(memory, Self.memoryKey)
            try? await assistant.setStudy(memory.study)
        }
        for news in ChatRecord.news(in: merged.chats, for: history) {
            // The one on the screen goes on there, unless an answer is on its way into it.
            let isShown = session.id == news.id
            if isShown && isAnswering { continue }
            history.removeAll { $0.id == news.id }
            history.append(news)
            ChatFiles.write(news)
            if isShown { await resume(news) }
        }
        history.sort { $0.date > $1.date }
    }
}

/// The conversations on this device, each in a file of its own.
private enum ChatFiles {
    private static let folder = URL.applicationSupportDirectory.appending(path: "Chats", directoryHint: .isDirectory)

    /// Another app's id can have anything in it, also what a file's name cannot.
    private static func file(_ id: String) -> URL {
        let name = id.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(CharacterSet(charactersIn: "-_"))) ?? ""
        return folder.appending(path: "\(name.prefix(200)).json")
    }

    static func read() -> [ChatSession] {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return files.compactMap { try? JSONDecoder().decode(ChatSession.self, from: Data(contentsOf: $0)) }
            .sorted { $0.date > $1.date }
    }

    static func write(_ session: ChatSession) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? JSONEncoder().encode(session).write(to: file(session.id), options: .atomic)
    }

    static func delete(_ id: String) { try? FileManager.default.removeItem(at: file(id)) }
}
