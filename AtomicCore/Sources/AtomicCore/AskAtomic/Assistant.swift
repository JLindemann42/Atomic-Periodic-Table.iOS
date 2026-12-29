import Foundation
import JavaScriptCore

/// Ask Atomic: answers questions from the app's own data, on the device. The engine is the web version's port of
/// Android's, bundled by `tools/port/ai.mjs` and run by JavaScriptCore. An actor, because loading takes about half a
/// second and an answer up to a few tenths.
public actor Assistant {
    public enum Failure: Error { case missing(String), script(String) }

    /// What the user has bought, and the bonus on XP that comes with it, in percent.
    public struct Plan: Encodable, Equatable, Sendable {
        let tier: String
        let bonus: Int

        public init(tier: Tier, bonus: Int) {
            self.tier = tier.rawValue
            self.bonus = bonus
        }
    }

    private struct Start: Encodable {
        let language: String
        let interests: [String: Int]
        let study: [String: StudyCard]
    }

    private struct Place: Encodable {
        let screen: String?
        let element: String?
    }

    private struct Language: Encodable { let language: String? }
    private struct Question: Encodable { let question: String }
    private struct Deck: Encodable { let study: [String: StudyCard] }
    private struct Code: Encodable { let code, language: String }
    private struct Drawing: Decodable { let cards: [ChatCard] }
    private struct Nothing: Codable {}

    private let language: String
    private var memory: AssistantMemory
    private let shared: @Sendable (String) -> String?
    private var engine: JSValue?

    /// - Parameters:
    ///   - language: by the shared files' names, "pt" and "zh".
    ///   - shared: a file of Atomic-Shared-Data by its path, or nil when there is none.
    public init(language: String, memory: AssistantMemory = AssistantMemory(), shared: @escaping @Sendable (String) -> String?) {
        self.language = language
        self.memory = memory
        self.shared = shared
    }

    /// Loads the engine and its data. The other calls do so too when it has not been done.
    public func load() throws { _ = try loaded() }

    /// Called when the chat is opened: the screen it is over, by its name in `screen_chips.tsv`, and the element on it.
    /// - Returns: questions to suggest.
    public func open(screen: String?, element: String?) throws -> [String] {
        try call("open", Place(screen: screen, element: element))
    }

    public func ask(_ question: String, plan: Plan) throws -> AssistantReply {
        let _: Nothing = try call("setPlan", plan)
        // Apple's keyboards write "Poisson’s", which the engine only knows as "Poisson's".
        return try call("ask", Question(question: question.replacingOccurrences(of: "’", with: "'")))
    }

    public func greeting() throws -> String { try call("greeting", Nothing()) }

    public func suggestions() throws -> [String] { try call("suggestions", Nothing()) }

    /// Starts over, in the language of an earlier conversation or the app's.
    public func reset(language: String? = nil) throws {
        let _: Nothing = try call("reset", Language(language: language))
    }

    /// The study coach's cards after a sync, which can have brought some from another device.
    public func setStudy(_ study: [String: StudyCard]) throws {
        memory.study = study
        // Loading takes half a second, and reads them from there.
        guard engine != nil else { return }
        let _: Nothing = try call("setStudy", Deck(study: study))
    }

    /// The cards of a message from their code, as another device has kept them, without those that this version does not know.
    public func draw(_ code: String, language: String?) throws -> [ChatCard] {
        let drawing: Drawing = try call("draw", Code(code: code, language: language ?? self.language))
        return drawing.cards
    }

    // MARK: The engine

    private func loaded() throws -> JSValue {
        if let engine { return engine }
        guard let context = JSContext() else { throw Failure.script("No JavaScript context") }
        // The blocks are kept by the context, so they must not hold on to this actor.
        let shared = self.shared
        let readShared: @convention(block) (String) -> String? = { shared($0) }
        let readData: @convention(block) (String) -> String? = { try? Self.resource($0, "json") }
        context.setObject(readShared, forKeyedSubscript: "readShared" as NSString)
        context.setObject(readData, forKeyedSubscript: "readData" as NSString)
        context.evaluateScript(try Self.resource("ask-atomic-engine", "js"))
        if let error = context.exception { throw Failure.script(Self.describe(error)) }
        guard let function = context.objectForKeyedSubscript("askAtomic"), !function.isUndefined else {
            throw Failure.missing("askAtomic")
        }
        let start = Start(language: language, interests: memory.interests, study: memory.study)
        let _: Nothing = try call("start", start, on: function)
        engine = function
        return function
    }

    private func call<Input: Encodable, Output: Decodable>(_ name: String, _ input: Input) throws -> Output {
        try call(name, input, on: loaded())
    }

    private func call<Input: Encodable, Output: Decodable>(_ name: String, _ input: Input, on function: JSValue) throws -> Output {
        let json = String(decoding: try JSONEncoder().encode(input), as: UTF8.self)
        let result = function.call(withArguments: [name, json])
        if let error = function.context.exception {
            // Left there it would be reported again by the next call.
            function.context.exception = nil
            throw Failure.script(Self.describe(error))
        }
        guard let text = result?.toString() else { throw Failure.missing(name) }
        return try JSONDecoder().decode(Output.self, from: Data(text.utf8))
    }

    private static func describe(_ error: JSValue) -> String {
        "\(error) \(error.objectForKeyedSubscript("stack")?.toString() ?? "")"
    }

    private static func resource(_ name: String, _ type: String) throws -> String {
        guard let url = Bundle.module.url(forResource: name, withExtension: type) else { throw Failure.missing(name) }
        return try String(contentsOf: url, encoding: .utf8)
    }
}
