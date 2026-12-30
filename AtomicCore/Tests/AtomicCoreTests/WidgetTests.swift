import XCTest
@testable import AtomicCore

final class DailyContentTests: XCTestCase {
    private let utc = TimeZone(identifier: "UTC")!

    private func content(_ language: String) throws -> DailyContent {
        let repository = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try DailyContent(json: Data(contentsOf: repository.appendingPathComponent("AtomicWidgets/Daily/daily-\(language).json")))
    }

    private func date(_ text: String) throws -> Date { try XCTUnwrap(ISO8601DateFormatter().date(from: text)) }

    func testEveryLanguageHasAllThatTheWidgetsShow() throws {
        for language in SharedData.languages {
            let content = try content(language)
            XCTAssertEqual(content.elements.count, 118, language)
            XCTAssertEqual(content.elements.first?.key, "hydrogen", language)
            XCTAssertEqual(content.elements.last?.key, "oganesson", language)
            XCTAssertEqual(content.facts.count, 10, language)
            XCTAssertEqual(content.dataFacts.count, 20, language)
            for element in content.elements {
                XCTAssertFalse(element.name.isEmpty || element.symbol.isEmpty || element.description.isEmpty, "\(language) \(element.key)")
            }
            for fact in content.facts + content.dataFacts { XCTAssertFalse(fact.isEmpty || fact.contains("**"), language) }
        }
    }

    /// What Android's widgets showed on these days.
    func testTheDaysAreAndroids() throws {
        let content = try content("en")
        let tuesday = try date("2026-12-29T12:00:00Z")
        XCTAssertEqual(content.element(on: tuesday, in: utc)?.name, "Fluorine")
        XCTAssertEqual(content.number(on: tuesday, in: utc), 9)
        XCTAssertEqual(content.fact(on: tuesday, in: utc), "Fun fact: Gold never rusts or corrodes. It stays shiny forever!")
        let wednesday = try date("2026-12-30T12:00:00Z")
        XCTAssertEqual(content.element(on: wednesday, in: utc)?.name, "Neon")
        XCTAssertEqual(content.fact(on: wednesday, in: utc), content.dataFacts[2])
    }

    func testTheYearStartsWithHydrogen() throws {
        let content = try content("en")
        XCTAssertEqual(content.number(on: try date("2027-01-01T00:00:00Z"), in: utc), 1)
        // The 118th day, and the one after it.
        XCTAssertEqual(content.number(on: try date("2027-04-28T12:00:00Z"), in: utc), 118)
        XCTAssertEqual(content.number(on: try date("2027-04-29T12:00:00Z"), in: utc), 1)
    }

    func testTheDayIsTheOneWhereTheUserIs() throws {
        let evening = try date("2026-12-29T20:00:00Z")
        XCTAssertEqual(DailyContent.day(of: evening, in: utc), 363)
        XCTAssertEqual(DailyContent.day(of: evening, in: try XCTUnwrap(TimeZone(identifier: "Asia/Tokyo"))), 364)
    }
}

final class WidgetLinkTests: XCTestCase {
    func testLinksComeBackAsTheyWere() {
        let links: [WidgetLink] = [
            .element("iron"), .ask(nil), .ask("Hur mycket väger 50 % av järn & kol? #1 + 2"), .table, .games, .molarMass,
            .game("element_symbols"), .learn, .entry("guide 1/ä"),
        ]
        for link in links { XCTAssertEqual(WidgetLink(link.url), link) }
    }

    func testOtherAddressesAreNot() throws {
        for text in ["https://element/iron", "atomic-widget://settings", "atomic-widget://element", "atomic-widget:iron", "atomic-widget://game/"] {
            XCTAssertNil(WidgetLink(try XCTUnwrap(URL(string: text))), text)
        }
    }
}
