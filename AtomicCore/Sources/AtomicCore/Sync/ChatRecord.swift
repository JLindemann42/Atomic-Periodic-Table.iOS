import Foundation

/// A conversation with Ask Atomic as the account keeps it, in the format that all the platforms read. A chart is kept
/// as what it is of, and an answer's buttons as one text, both by the engine's own codes.
public struct ChatRecord: Equatable, Sendable {
    struct Message: Equatable, Sendable {
        var id: String
        var text: String
        var isFromUser: Bool
        var time: Int64
        var actions: String?
        var card: String?
        /// What the account has for it, with whatever another app has added.
        var raw: [String: FirestoreValue] = [:]
    }

    static let mostKept = 20

    public var id: String
    var title: String
    /// When it was last added to, in milliseconds since 1970.
    var time: Int64
    var language: String
    var messages: [Message]
    var raw: [String: FirestoreValue] = [:]

    // MARK: The account's document

    init?(_ value: FirestoreValue) {
        guard case .map(let raw) = value, !raw.isEmpty else { return nil }
        self.raw = raw
        id = raw["id"]?.text ?? ""
        title = raw["title"]?.text ?? ""
        time = raw["timestamp"]?.whole ?? 0
        language = raw["language"]?.text ?? "en"
        messages = (raw["messages"]?.items ?? []).compactMap { item in
            guard case .map(let raw) = item, !raw.isEmpty else { return nil }
            return Message(
                id: raw["id"]?.text ?? "", text: raw["text"]?.text ?? "", isFromUser: raw["isFromUser"]?.flag ?? true,
                time: raw["timestamp"]?.whole ?? 0, actions: raw["actions"]?.text, card: raw["cards"]?.text, raw: raw
            )
        }
    }

    var document: FirestoreValue {
        var fields = raw
        fields["id"] = .string(id)
        fields["title"] = .string(title)
        fields["timestamp"] = .integer(time)
        fields["language"] = .string(language)
        fields["messages"] = .array(messages.map { message in
            var fields = message.raw
            fields["id"] = .string(message.id)
            fields["text"] = .string(message.text)
            fields["isFromUser"] = .bool(message.isFromUser)
            fields["timestamp"] = .integer(message.time)
            if let actions = message.actions, !actions.isEmpty { fields["actions"] = .string(actions) }
            if let card = message.card, !card.isEmpty { fields["cards"] = .string(card) }
            return .map(fields)
        })
        return .map(fields)
    }

    // MARK: This device's conversations

    /// Nil when nothing has been asked in it.
    public init?(_ session: ChatSession) {
        guard let title = session.title else { return nil }
        id = session.id
        self.title = title
        time = session.date.milliseconds
        language = session.language ?? "en"
        messages = session.messages.map {
            Message(
                id: $0.id, text: $0.text, isFromUser: $0.isFromUser, time: ($0.date ?? session.date).milliseconds,
                actions: ChatAction.encode($0.actions), card: $0.cardCode
            )
        }
    }

    /// Its charts are drawn when it is opened.
    public var session: ChatSession {
        ChatSession(id: id, date: Date(milliseconds: time), language: language, messages: messages.map {
            ChatMessage(
                id: $0.id, $0.text, isFromUser: $0.isFromUser, date: Date(milliseconds: $0.time),
                actions: ChatAction.decode($0.actions), cardCode: $0.card
            )
        })
    }

    /// The conversations that a sync has brought or made longer.
    public static func news(in merged: [ChatRecord], for history: [ChatSession]) -> [ChatSession] {
        merged.filter { record in
            guard !record.id.isEmpty else { return false }
            guard let mine = history.first(where: { $0.id == record.id }) else { return true }
            let time = mine.date.milliseconds
            return record.time > time || record.time == time && record.messages.count > mine.messages.count
        }
        .map(\.session)
    }

    // MARK: Merging

    /// Those of both, and of one that is on both sides the one added to last. The newest are kept.
    /// - Parameter deleted: those that were deleted here, and when. One that has gone on elsewhere since comes back.
    static func merge(local: [ChatRecord], cloud: [ChatRecord], deleted: [String: Int64]) -> [ChatRecord] {
        var byID: [String: ChatRecord] = [:]
        for theirs in cloud where !theirs.id.isEmpty {
            if let time = deleted[theirs.id], time >= theirs.time { continue }
            byID[theirs.id] = theirs
        }
        for mine in local {
            guard let theirs = byID[mine.id] else {
                byID[mine.id] = mine
                continue
            }
            let isMine = mine.time != theirs.time ? mine.time > theirs.time : mine.messages.count > theirs.messages.count
            if isMine { byID[mine.id] = mine.carrying(theirs) }
        }
        let all = byID.values + cloud.filter(\.id.isEmpty)
        return Array(all.sorted { ($1.time, $0.id) < ($0.time, $1.id) }.prefix(mostKept))
    }

    /// With what another app has added to the account's copy.
    private func carrying(_ theirs: ChatRecord) -> ChatRecord {
        var mine = self
        mine.raw = theirs.raw
        let known = Dictionary(theirs.messages.map { ($0.id, $0.raw) }, uniquingKeysWith: { first, _ in first })
        for index in mine.messages.indices where !mine.messages[index].id.isEmpty {
            mine.messages[index].raw = known[mine.messages[index].id] ?? [:]
        }
        return mine
    }

    static func differ(_ merged: [ChatRecord], _ cloud: [ChatRecord]) -> Bool {
        func signs(_ list: [ChatRecord]) -> [String] { list.map { "\($0.id)|\($0.time)|\($0.messages.count)" }.sorted() }
        return signs(merged) != signs(cloud)
    }
}

/// An answer's buttons as one text: control characters are between the buttons, their parts and their values.
extension ChatAction {
    private static let record: Character = "\u{1E}"
    private static let unit: Character = "\u{1F}"
    private static let group: Character = "\u{1D}"

    static func encode(_ actions: [ChatAction]) -> String? {
        func clean(_ text: String) -> String { text.filter { ![record, unit, group].contains($0) } }
        guard !actions.isEmpty else { return nil }
        return actions.map { action in
            let args = action.args.sorted { $0.key < $1.key }.map { "\(clean($0.key))=\(clean($0.value))" }
            return [clean(action.label), clean(action.target), args.joined(separator: String(group))].joined(separator: String(unit))
        }
        .joined(separator: String(record))
    }

    static func decode(_ text: String?) -> [ChatAction] {
        (text ?? "").split(separator: record).compactMap { button in
            let parts = button.split(separator: unit, omittingEmptySubsequences: false).map(String.init)
            guard parts.count >= 2, !parts[0].trimmed.isEmpty, !parts[1].isEmpty else { return nil }
            var args: [String: String] = [:]
            for pair in parts.count > 2 ? parts[2].split(separator: group) : [] {
                guard let equals = pair.firstIndex(of: "="), equals != pair.startIndex else { continue }
                args[String(pair[..<equals])] = String(pair[pair.index(after: equals)...])
            }
            return ChatAction(label: parts[0], target: parts[1], args: args)
        }
    }
}
