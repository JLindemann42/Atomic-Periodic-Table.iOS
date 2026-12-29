import XCTest
@testable import AtomicCore

final class LearnPostTests: XCTestCase {
    /// A post as the homepage sends it.
    private func post(
        _ title: String = "A post", _ content: String, categories: [String] = ["uncategorized"], tags: [String] = ["article"],
        id: Int = 7, image: String = ""
    ) -> [String: Any] {
        func term(_ taxonomy: String) -> (String) -> [String: Any] {
            { ["taxonomy": taxonomy, "slug": $0, "name": $0] }
        }
        return [
            "id": id, "date_gmt": "2026-10-30T09:00:00", "title": ["rendered": title], "content": ["rendered": content],
            "jetpack_featured_media_url": image,
            "_embedded": ["wp:term": [categories.map(term("category")), tags.map(term("post_tag"))]],
        ]
    }

    private func parse(_ posts: [String: Any]...) throws -> [LearnEntry] {
        try WordPressPosts.parse(JSONSerialization.data(withJSONObject: posts))
    }

    private func guide(_ content: String, tags: [String] = []) throws -> LearnEntry {
        try XCTUnwrap(parse(post("G", content, categories: ["guides"], tags: tags)).first)
    }

    private func blocks(_ content: String) throws -> [LearnBlock] {
        try XCTUnwrap(parse(post("P", content)).first).sections[0].blocks
    }

    func testArticle() throws {
        let entry = try XCTUnwrap(parse(post(
            "Atomic 5.3.0 &#8211; AI Enhanced", "<p>First</p><h2>Part</h2><p>Second</p>", id: 11031,
            image: "https://i0.wp.com/a.jpg?fit=1280%2C720&ssl=1"
        )).first)
        XCTAssertEqual(entry.id, "post-11031")
        XCTAssertEqual(entry.kind, .article)
        XCTAssertEqual(entry.title, "Atomic 5.3.0 – AI Enhanced")
        XCTAssertEqual(entry.tile, "At")
        XCTAssertEqual(entry.published?.timeIntervalSince1970, 1_793_350_800)
        XCTAssertEqual(entry.sections.map(\.title), ["Atomic 5.3.0 – AI Enhanced"])
        XCTAssertEqual(entry.sections[0].blocks, [.text(RichText("First")), .heading("Part"), .text(RichText("Second"))])
        let url = try XCTUnwrap(entry.imageURL)
        XCTAssertEqual(WordPressPosts.thumbnail(url, width: 168).absoluteString, "https://i0.wp.com/a.jpg?w=168&ssl=1")
    }

    func testOnlyGuidesAndArticlesAreKept() throws {
        let broken: [String: Any] = ["id": 9]
        let kept = try parse(
            post("One", "<p>Yes</p>", id: 1), post("Two", "<p>No tag</p>", tags: [], id: 2), broken,
            post("Three", "<p>Yes</p>", categories: ["guides"], tags: [], id: 4), post("Script", "<script>x()</script>", id: 5)
        )
        XCTAssertEqual(kept.map(\.id), ["post-1", "post-4"])
    }

    func testGuideTags() throws {
        let entry = try guide("<p>One</p>", tags: ["Beginner", "chemistry", "introduction", "atoms", "guide"])
        XCTAssertEqual(entry.subject, .introduction)
        XCTAssertEqual(entry.level, .beginner)
        XCTAssertEqual(entry.topic, "Atoms")
        XCTAssertNil(try guide("<p>One</p>", tags: ["biology"]).topic)
        XCTAssertEqual(try guide("<p>One</p>", tags: ["advanced", "guide", "water"]).subject, .water)
        XCTAssertNil(try guide("<p>One</p>", tags: ["advanced", "guide", "water"]).topic)
        XCTAssertEqual(try guide("<p>One</p>").subject, .chemistry)
    }

    func testSections() throws {
        let entry = try guide("<p>Intro</p><h2>Ionic</h2><p>One</p><h3>Lattices</h3><h2>Empty</h2><h2>Last</h2><p>Two</p>")
        XCTAssertEqual(entry.sections.map(\.title), ["G", "Ionic", "Last"])
        XCTAssertEqual(entry.sections[1].blocks, [.text(RichText("One")), .heading("Lattices")])
    }

    private let quiz = """
        <h2>Check yourself</h2>
        <p class="wp-block-paragraph"><strong>1. What opens?</strong></p>

        <ul class="wp-block-list"><li>A) It&#8217;s a star</li>

        <li>B) Its page</li><li>C) The table</li></ul>
        <p><strong>2. The molar mass of CO<sub>2</sub>?</strong></p>
        <ul><li>A) One</li><li>B) Two</li><li>C) The <em>tool</em></li></ul>
        <details class="wp-block-details"><summary>Show answers</summary><p><em>1. B · 2. C</em></p></details>
        """

    func testQuiz() throws {
        let blocks = try guide(quiz).sections[0].blocks
        guard blocks.count == 2, case .quiz(let first) = blocks[0], case .quiz(let second) = blocks[1] else {
            return XCTFail("\(blocks)")
        }
        XCTAssertEqual(first.question.plain, "What opens?")
        XCTAssertTrue(first.question.runs[0].style.bold)
        XCTAssertEqual(first.options.map(\.plain), ["It’s a star", "Its page", "The table"])
        XCTAssertEqual(first.correct, 1)
        XCTAssertEqual(second.question.runs.map(\.text), ["The molar mass of CO", "2", "?"])
        XCTAssertEqual(second.question.runs[1].style.script, .subscripted)
        XCTAssertEqual(second.correct, 2)
    }

    func testListsThatAreNoQuiz() throws {
        // No answers, an answer that is not among the options, and a list without letters.
        for content in [
            "<p>1. Which?</p><ul><li>A) One</li><li>B) Two</li></ul>",
            "<p>1. Which?</p><ul><li>A) One</li><li>B) Two</li></ul><details><p>1. D</p></details>",
            "<p>1. Steps</p><ul><li>First</li><li>Second</li></ul><details><p>1. A</p></details>",
        ] {
            let blocks = try guide(content).sections[0].blocks
            XCTAssertFalse(blocks.contains { if case .quiz = $0 { true } else { false } }, content)
        }
    }

    func testQuickCheckAndOrbitals() throws {
        let blocks = try guide("""
            <p>Q: How many?</p><p>A: Ten.</p><p>Q: Why?</p><p>After</p>
            <p>[orbitals] O | Oxygen | 1s2 2s2 2p4 | two unpaired</p><p>[orbitals] O | Oxygen | nothing</p>
            """).sections[0].blocks
        XCTAssertEqual(blocks, [
            .check(question: "How many?", answer: "Ten."), .text(RichText("Q: Why?")), .text(RichText("After")),
            .orbitals(OrbitalDiagram(symbol: "O", name: "Oxygen", configuration: "1s2 2s2 2p4", note: "two unpaired")),
            .text(RichText("[orbitals] O | Oxygen | nothing")),
        ])
        XCTAssertEqual(try self.blocks("<p>Q: Why?</p><p>A: So.</p>"), [.text(RichText("Q: Why?")), .text(RichText("A: So."))])
    }

    func testTextLosesWhatIsUnsafe() throws {
        let blocks = try blocks("""
            <p class="x" onclick="evil()"><strong>Bold</strong> <a href="https://a.se">link</a> <a href="javascript:evil()">bad</a>\
            <script>evil()</script></p><iframe src='https://a.se'></iframe><hr><style>a{}</style>
            """)
        guard blocks.count == 1, case .text(let text) = blocks[0] else { return XCTFail("\(blocks)") }
        XCTAssertEqual(text.plain, "Bold link bad")
        XCTAssertEqual(text.runs.compactMap(\.style.link?.absoluteString), ["https://a.se"])
    }

    func testListsFiguresAndTables() throws {
        XCTAssertEqual(
            try blocks("<ol><li>First</li><li>Second</li></ol><ul><li>One</li></ul>"),
            [.list([RichText("First"), RichText("Second")], isOrdered: true), .list([RichText("One")], isOrdered: false)]
        )
        let image = try XCTUnwrap(URL(string: "https://a.se/i.png"))
        XCTAssertEqual(
            try blocks(#"<figure><img src="https://a.se/i.png"><figcaption>Neon</figcaption></figure><p>T<img src="data:x"></p>"#),
            [.image(image, caption: "Neon"), .text(RichText("T"))]
        )
        XCTAssertEqual(
            try blocks("<figure><table><thead><tr><th>A<th>B</tr></thead><tr><td>1<td>2</table></figure>"),
            [.table([[RichText("A"), RichText("B")], [RichText("1"), RichText("2")]])]
        )
        XCTAssertEqual(try blocks("<div><div><p>One</p></div><div><p>Two</p></div></div>"), [.text(RichText("One")), .text(RichText("Two"))])
    }

    func testAskAtomic() throws {
        let entry = try guide("<p>One</p><h2>Ask Atomic</h2><ul><li>“Why?”</li><li>How?</li></ul>")
        XCTAssertEqual(entry.sections[1].blocks, [.ask(["Why?", "How?"])])
    }

    func testDrawing() throws {
        let blocks = try blocks("""
            <figure><svg xmlns="x" viewBox="0 0 200 100" width="200" onload="evil()" aria-label="Two atoms" style="font-family:system-ui">
            <defs><marker id="a" refX="9" orient="auto-start-reverse"><path d="M0 0L10 5z"/></marker></defs>
            <a href="https://a.se"><rect x="1" fill="url(https://a.se)"/></a><rect x="2" fill="url(#g)"/><script>evil()</script>
            <text x="3">H &amp; O</text></svg><figcaption>Atoms</figcaption></figure>
            """)
        guard blocks.count == 1, case .drawing(let drawing, let caption) = blocks[0] else { return XCTFail("\(blocks)") }
        XCTAssertEqual(caption, "Atoms")
        XCTAssertEqual(drawing.label, "Two atoms")
        XCTAssertEqual(drawing.ratio, 0.5)
        for part in ["viewBox=\"0 0 200 100\"", "refX=\"9\"", "url(#g)", "H &amp; O"] { XCTAssertTrue(drawing.markup.contains(part), part) }
        for part in ["evil", "a.se", "system-ui"] { XCTAssertFalse(drawing.markup.contains(part), part) }
    }

    func testReadingTime() throws {
        let words = Array(repeating: "word", count: 500).joined(separator: " ")
        XCTAssertEqual(try parse(post("P", "<p>\(words)</p>")).first?.minutes, 3)
    }

    func testOrbitals() {
        XCTAssertEqual(OrbitalFill.parse("1s2 2p4 3d5 2p7").map(\.boxes), [[2], [2, 1, 1], [1, 1, 1, 1, 1]])
        XCTAssertEqual(OrbitalFill.format("1s2 3d10"), "1s² 3d¹⁰")
    }

    func testCoverPanel() {
        func cover(_ parts: [(x: Range<Int>, y: Range<Int>, shade: UInt8)]) -> [UInt8] {
            var pixels = [UInt8](repeating: 210, count: 800 * 600 * 4)
            for at in stride(from: 3, to: pixels.count, by: 4) { pixels[at] = 255 }
            for part in parts {
                for y in part.y { for x in part.x { for c in 0..<3 { pixels[(y * 800 + x) * 4 + c] = part.shade } } }
            }
            return pixels
        }
        let found = CoverPanel.find(pixels: cover([(330..<767, 171..<429, 255), (400..<700, 200..<400, 90)]), width: 800, height: 600)
        XCTAssertEqual(found, CoverPanel.Box(x: 330, y: 171, width: 437, height: 258))
        let usual = CoverPanel.usual(width: 800, height: 600)
        XCTAssertEqual(CoverPanel.find(pixels: cover([]), width: 800, height: 600), usual)
        XCTAssertEqual(CoverPanel.find(pixels: cover([(0..<800, 0..<600, 255)]), width: 800, height: 600), usual)
    }
}

final class LearnContentTests: XCTestCase {
    private func guide(
        _ id: String, _ subject: LearnSubject = .chemistry, level: LearnLevel? = nil, topic: String? = nil,
        published: Double? = nil, opening: String? = nil, sections: Int = 0
    ) -> LearnEntry {
        var all = (0..<sections).map { LearnSection(title: "\($0)", blocks: []) }
        if let opening { all.insert(LearnSection(title: id, blocks: [.text(RichText(opening))]), at: 0) }
        return LearnEntry(
            id: id, kind: .guide, subject: subject, topic: topic, level: level, title: id, minutes: 5, sections: all,
            imageURL: nil, published: published.map(Date.init(timeIntervalSince1970:))
        )
    }

    private func reading(_ states: [String: (Int, Bool, Double)]) -> LearnProgress {
        LearnProgress(states: states.mapValues { .init(section: $0.0, isFinished: $0.1, opened: Date(timeIntervalSince1970: $0.2)) })
    }

    func testOrder() {
        let content = LearnContent([
            guide("none"), guide("later", level: .beginner, published: 2, opening: "Guide 1 of 20"),
            guide("ten", level: .beginner, published: 1, opening: "Guide 10 of 20"),
            guide("two", level: .beginner, published: 1, opening: "Guide 2 of 20"), guide("hard", level: .advanced),
            guide("other", .physics, level: .beginner),
        ])
        let levels = content.guidesByLevel(.chemistry)
        XCTAssertEqual(levels.map(\.level), [.beginner, .advanced, nil])
        XCTAssertEqual(levels[0].guides.map(\.id), ["two", "ten", "later"])
        XCTAssertEqual(content.shelf(.chemistry, count: 2, reading(["two": (0, true, 1)])).map(\.id), ["ten", "later"])
        XCTAssertEqual(content.currentLevel(.chemistry, reading(["two": (0, true, 1)]))?.guides.map(\.id), ["ten", "later", "two"])
        XCTAssertNil(content.currentLevel(.biology, LearnProgress()))
    }

    func testCurrentSubject() {
        let content = LearnContent([guide("i", .introduction), guide("c1"), guide("c2"), guide("p", .physics), guide("b", .biology)])
        XCTAssertEqual(content.currentSubject(LearnProgress()), .introduction)
        // The guide being read, whatever has been finished since; without one, the guide read last.
        XCTAssertEqual(content.currentSubject(reading(["p": (1, false, 5), "c1": (0, true, 9)])), .physics)
        XCTAssertEqual(content.currentSubject(reading(["i": (0, true, 3), "c1": (0, true, 9)])), .chemistry)
        XCTAssertEqual(content.currentSubject(reading(["i": (0, true, 1), "p": (0, true, 3)])), .biology)
        XCTAssertEqual(content.currentSubject(reading(["b": (0, true, 3)])), .introduction)
        let all = Dictionary(uniqueKeysWithValues: content.guides.map { ($0.id, (0, true, 1.0)) })
        XCTAssertNil(content.currentSubject(reading(all)))
    }

    func testBandOrder() {
        let some = LearnContent([guide("i", .introduction), guide("c"), guide("p", .physics), guide("b", .biology)])
        XCTAssertEqual(some.bandOrder(from: .introduction), [.introduction, .chemistry, .physics, .biology, .mathematics, .water])
        let every = LearnContent(LearnSubject.allCases.map { guide($0.rawValue, $0) })
        XCTAssertEqual(every.bandOrder(from: .physics), [.physics, .mathematics, .biology, .water, .introduction, .chemistry])
        // Every guide read.
        XCTAssertEqual(every.bandOrder(from: nil), LearnSubject.allCases)
    }

    func testProgress() {
        let content = LearnContent([guide("done", sections: 4), guide("half", level: .beginner, sections: 4), guide("p", .physics, sections: 2)])
        var progress = LearnProgress()
        progress.open("half", section: 2)
        progress.open("done", section: 3)
        progress.finish("done")
        XCTAssertEqual(progress.section("done"), 0)
        XCTAssertEqual(progress.inProgress(in: content)?.id, "half")
        XCTAssertEqual(content.progress(progress), GuideProgress(finished: 1, total: 3, percent: 50))
        XCTAssertEqual(content.progress(of: .physics, progress), GuideProgress(finished: 0, total: 1, percent: 0))
        XCTAssertEqual(content.progress(of: LearnLevel.beginner, progress).percent, 50)
        XCTAssertEqual(LearnContent([]).progress(progress).percent, 0)
    }

    func testJourney() {
        func journey(_ finished: Int) -> GuideProgress.Journey { GuideProgress(finished: finished, total: 53, percent: 0).journey }
        XCTAssertEqual([0, 1, 13, 14, 26, 27, 39, 40, 52, 53].map(journey), [
            .new, .started, .started, .quarter, .quarter, .half, .half, .most, .most, .all,
        ])
    }

    func testSearch() {
        let content = LearnContent([guide("Electron configuration", level: .beginner, topic: "Atoms"), guide("Decay", .physics)])
        XCTAssertEqual(content.search("  ELECTRON   config ").map(\.id), ["Electron configuration"])
        XCTAssertEqual(content.search("physics").map(\.id), ["Decay"])
        XCTAssertEqual(content.search("beginner atoms").count, 1)
        XCTAssertTrue(content.search("electron decay").isEmpty)
        XCTAssertTrue(content.search("   ").isEmpty)
    }
}
