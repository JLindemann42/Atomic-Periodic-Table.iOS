import XCTest
@testable import AtomicCore

final class AssistantTests: XCTestCase {
    private struct Expected: Decodable {
        let question, language, text: String
        let cards: [ChatCard]
    }

    private func assistant(_ language: String = "en", memory: AssistantMemory = AssistantMemory()) -> Assistant {
        Assistant(language: language, memory: memory) { path in
            try? String(decoding: SharedData.file(path), as: UTF8.self)
        }
    }

    private let everything = Assistant.Plan(tier: .proPlus, bonus: 0)

    /// The engine has to say here what it says in Node, where it was compared with the web version.
    func testAnswersAsTheWebVersion() async throws {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("ask-atomic-answers.json")
        let expected = try JSONDecoder().decode([Expected].self, from: Data(contentsOf: file))
        XCTAssertGreaterThan(expected.count, 5)
        let assistant = assistant()
        for answer in expected {
            try await assistant.reset()
            let reply = try await assistant.ask(answer.question, plan: everything)
            XCTAssertEqual(reply.text, answer.text, answer.question)
            XCTAssertEqual(reply.language, answer.language, answer.question)
            XCTAssertEqual(try comparable(reply.cards), try comparable(answer.cards), answer.question)
        }
    }

    /// The cards as JSON, with twelve digits of each number: the last ones of a logarithm differ between JavaScriptCore
    /// and Node.
    private func comparable(_ cards: [ChatCard]) throws -> NSArray {
        func rounded(_ value: Any) -> Any {
            switch value {
            case let list as [Any]: list.map(rounded)
            case let fields as [String: Any]: fields.mapValues(rounded)
            case let number as NSNumber: String(format: "%.12g", number.doubleValue)
            default: value
            }
        }
        let json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(cards))
        return try XCTUnwrap(rounded(json) as? NSArray)
    }

    /// Several things asked for in one message, which every platform answers alike (`corpus/several.tsv`).
    func testAnswersEverythingAskedInOneMessage() async throws {
        let assistant = assistant()
        var last = ""
        var count = 0
        for line in String(decoding: try SharedData.file("corpus/several.tsv"), as: UTF8.self).split(whereSeparator: \.isNewline) {
            if line.hasPrefix("#") || line.hasPrefix("id\t") { continue }
            let cells = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            if cells[1].isEmpty || cells[1] != last { try await assistant.reset(language: cells[2]) }
            last = cells[1]
            let reply = try await assistant.ask(cells[3].replacingOccurrences(of: "\\n", with: "\n"), plan: everything)

            var rest = reply.text[...]
            for said in cells[4].components(separatedBy: " | ") {
                guard let range = rest.range(of: said) else {
                    XCTFail("\(cells[0]): \"\(said)\" is missing from: \(reply.text)")
                    break
                }
                rest = rest[range.upperBound...]
            }
            let places = cells[5].isEmpty ? [] : cells[5].components(separatedBy: " | ").map { $0.split(separator: " ").count }
            XCTAssertEqual(ChatMessage(reply).pieces.map(\.cards.count).filter { $0 > 0 }, places, cells[0])
            XCTAssertEqual(reply.tiles.map(\.key), cells[6].split(separator: " ").map(String.init), cells[0])
            if let code = reply.cardCode {
                let drawn = try await assistant.draw(code, language: reply.language)
                XCTAssertEqual(drawn, reply.cards, cells[0])
            }
            count += 1
        }
        XCTAssertGreaterThan(count, 60)
    }

    func testUnderstandsTheApostropheOfAppleKeyboards() async throws {
        let assistant = assistant()
        let straight = try await assistant.ask("What is the Poisson's ratio of iron?", plan: everything)
        try await assistant.reset()
        let curly = try await assistant.ask("What is the Poisson’s ratio of iron?", plan: everything)
        XCTAssertNil(curly.declined)
        XCTAssertEqual(curly.text, straight.text)
    }

    func testQuizIsPlayedToItsEnd() async throws {
        let assistant = assistant()
        var reply = try await assistant.ask("quiz me on noble gases", plan: everything)
        let total = try XCTUnwrap(reply.quiz).total
        for done in 0..<total {
            let quiz = try XCTUnwrap(reply.quiz)
            XCTAssertEqual(quiz.done, done)
            XCTAssertTrue(quiz.options.contains(try XCTUnwrap(quiz.answer)))
            let pick = try XCTUnwrap(quiz.options.last)
            reply = try await assistant.ask(pick, plan: everything)
            XCTAssertEqual(reply.quiz?.isRight, pick == quiz.answer)
        }
        XCTAssertNil(reply.quiz?.question)
        XCTAssertEqual(reply.quiz?.done, total)
    }

    /// The study coach asks again what was answered, so a right answer has to leave it a card that can be read.
    func testRightAnswerComesBackLater() async throws {
        let assistant = assistant()
        var reply = try await assistant.ask("quiz me on noble gases", plan: everything)
        while let answer = reply.quiz?.answer, reply.quiz?.question != nil {
            reply = try await assistant.ask(answer, plan: everything)
            XCTAssertEqual(reply.quiz?.isRight, true)
        }
        XCTAssertFalse(reply.memory.study.isEmpty)
        for (key, card) in reply.memory.study {
            XCTAssertGreaterThan(card.due, card.last, key)
            XCTAssertEqual(card.lapses, 0, key)
        }
    }

    func testBareQuizIsACardToo() async throws {
        let quiz = try await assistant().ask("quiz me", plan: everything).quiz
        XCTAssertNotNil(quiz?.question)
        XCTAssertEqual(quiz?.total, 5)
    }

    func testOpensWithQuestionsAndGreeting() async throws {
        let assistant = assistant()
        let suggestions = try await assistant.open(screen: "ph", element: nil)
        XCTAssertFalse(suggestions.isEmpty)
        let greeting = try await assistant.greeting()
        XCTAssertFalse(greeting.isEmpty)
    }

    func testMemoryGoesOn() async throws {
        let first = try await assistant().ask("Tell me about gold", plan: everything)
        XCTAssertEqual(first.memory.interests["gold"], 1)
        let second = try await assistant(memory: first.memory).ask("Tell me about gold", plan: everything)
        XCTAssertEqual(second.memory.interests["gold"], 2)
    }
}

final class ChatTests: XCTestCase {
    func testTextHasHeadingsListsAndBold() {
        let text = ChatText("### Facts\n\n• **Mass**: 4 u\n2) second\n💡 Tip\nplain *leaning* and `code`")
        XCTAssertEqual(text.lines.map(\.kind), [.heading, .gap, .bullet, .numbered("2"), .tip, .paragraph])
        XCTAssertEqual(text.lines[2].text.plain, "Mass: 4 u")
        XCTAssertEqual(text.lines[2].text.runs.map(\.style.bold), [true, false])
        XCTAssertEqual(text.lines[5].text.runs.filter(\.style.italic).map(\.text), ["leaning"])
        XCTAssertEqual(text.lines[5].text.runs.filter(\.style.code).map(\.text), ["code"])
    }

    func testProductsAreNotItalic() {
        XCTAssertEqual(ChatText("2*3*4 = 24").plain, "2*3*4 = 24")
    }

    func testSessionIsNamedByItsFirstQuestion() {
        var session = ChatSession(messages: [ChatMessage("Hello!", isFromUser: false)])
        XCTAssertNil(session.title)
        session.messages.append(ChatMessage(String(repeating: "a", count: 41), isFromUser: true))
        XCTAssertEqual(session.title, String(repeating: "a", count: 37) + "...")
    }

    func testSessionSurvivesStorage() throws {
        let heatMap = """
        {"kind": "HeatMap", "title": "Density", "chart": {"min": "1", "max": "2", "cells": [
          {"key": "gold", "symbol": "Au", "row": 6, "column": 11, "share": 1, "label": "2"},
          {"key": "oganesson", "symbol": "Og", "row": 7, "column": 18, "share": null, "label": ""}]}}
        """
        var message = ChatMessage("Answer", isFromUser: false, actions: [ChatAction(label: "Open", target: "Ion", args: ["key": "gold"])])
        message.cards = [try JSONDecoder().decode(ChatCard.self, from: Data(heatMap.utf8))]
        let session = ChatSession(date: Date(timeIntervalSince1970: 1), language: "sv", messages: [message])
        XCTAssertEqual(try JSONDecoder().decode(ChatSession.self, from: JSONEncoder().encode(session)), session)
    }

    func testTextIsCutWhereItsCardsStand() throws {
        func card(_ title: String, at: Int? = nil) throws -> ChatCard {
            let place = at.map { ", \"at\": \($0)" } ?? ""
            let json = "{\"kind\": \"EmissionSpectrum\", \"title\": \"\(title)\"\(place), \"chart\": {\"symbol\": \"H\"}}"
            return try JSONDecoder().decode(ChatCard.self, from: Data(json.utf8))
        }
        func cut(_ text: String, _ cards: ChatCard...) -> [String] {
            var message = ChatMessage(text, isFromUser: false)
            message.cards = cards
            return message.pieces.map { "\($0.text)[\($0.cards.map(\.title).joined(separator: ","))]" }
        }
        XCTAssertEqual(cut("one\n\ntwo"), ["one\n\ntwo[]"])
        XCTAssertEqual(try cut("one\n\ntwo", card("a")), ["one\n\ntwo[a]"])
        XCTAssertEqual(try cut("one\n\ntwo", card("b", at: 3), card("a", at: 3), card("c")), ["one[b,a]", "two[c]"])
        XCTAssertEqual(try cut("one", card("a", at: 99)), ["one[a]"])
        // The other apps count in UTF-16.
        XCTAssertEqual(try cut("💡 é\n\ntwo", card("a", at: 4)), ["💡 é[a]", "two[]"])
    }

    func testAllowanceComesBackAtMidnight() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Europe/Stockholm"))
        // Half an hour before midnight in Stockholm.
        let evening = Date(timeIntervalSince1970: 1_767_220_200)
        var allowance = MessageAllowance()
        for _ in 0..<20 { allowance.count(at: evening, calendar: calendar) }
        XCTAssertEqual(allowance.left(.free, at: evening, calendar: calendar), 0)
        XCTAssertEqual(allowance.left(.pro, at: evening, calendar: calendar), 44)
        XCTAssertNil(allowance.left(.proPlus, at: evening, calendar: calendar))
        XCTAssertEqual(allowance.left(.free, at: evening.addingTimeInterval(3600), calendar: calendar), 16)
    }
}
