import Foundation

/// Turns the homepage's posts into Learn entries, by the same rules as the other Atomic apps:
/// - a post in the category "guides" or tagged "guide" is a guide, and every Heading 2 in it starts a section; its tags
///   say its subject, its level and its topic
/// - a post tagged "article" is an article
/// - any other post stays on the website
public enum WordPressPosts {
    static let base = URL(string: "https://jlindemann.se/homepage/")

    /// The address of one page of posts.
    public static func url(page: Int) -> URL? {
        URL(string: "https://jlindemann.se/homepage/?rest_route=/wp/v2/posts&per_page=100"
            + "&_fields=id,date_gmt,title,content,jetpack_featured_media_url,_links&_embed=wp:term&page=\(page)")
    }

    /// The entries in one page of posts. A post that cannot be read is skipped.
    public static func parse(_ json: Data) throws -> [LearnEntry] {
        try JSONDecoder().decode([Lossy<Post>].self, from: json).compactMap { $0.value.flatMap(entry) }
    }

    /// A small version of a picture. The site serves its pictures through Jetpack's image service, which resizes on
    /// request; anywhere else the original is all there is.
    public static func thumbnail(_ url: URL, width: Int) -> URL {
        guard let host = url.host(), resizer.first(in: host) != nil,
              var parts = URLComponents(url: url, resolvingAgainstBaseURL: true) else { return url }
        parts.percentEncodedQuery = "w=\(width)&ssl=1"
        return parts.url ?? url
    }

    private static let resizer = Pattern(#"^i[0-9]\.wp\.com$"#)

    // MARK: A post

    private struct Lossy<Value: Decodable>: Decodable {
        let value: Value?
        init(from decoder: Decoder) throws { value = try? Value(from: decoder) }
    }

    private struct Post: Decodable {
        struct Rendered: Decodable { let rendered: String }
        struct Term: Decodable {
            let taxonomy: String?
            let slug: String?
            let name: String?
        }

        let id: Int
        let date: String?
        let title: Rendered
        let content: Rendered
        let image: String?
        let terms: [String: [[Term]]]?

        enum CodingKeys: String, CodingKey {
            case id, title, content
            case date = "date_gmt"
            case image = "jetpack_featured_media_url"
            case terms = "_embedded"
        }
    }

    private static func entry(_ post: Post) -> LearnEntry? {
        let terms = (post.terms?["wp:term"] ?? []).flatMap { $0 }
        let slugs = Set(terms.compactMap { $0.slug?.lowercased() })
        let isGuide = slugs.contains("guides") || slugs.contains("guide")
        guard isGuide || slugs.contains("article") else { return nil }

        let title = HTML.decode(post.title.rendered).trimmed
        let body = HTML.parse(post.content.rendered)
        let sections = PostReader(title: title, isGuide: isGuide).sections(of: body)
        guard !sections.isEmpty else { return nil }

        let words = body.text.split(separator: " ").count
        return LearnEntry(
            id: "post-\(post.id)",
            kind: isGuide ? .guide : .article,
            subject: isGuide ? LearnSubject.allCases.first { slugs.contains($0.rawValue) } ?? .chemistry : nil,
            topic: isGuide ? topic(terms) : nil,
            level: isGuide ? LearnLevel.allCases.first { slugs.contains($0.rawValue) } : nil,
            title: title,
            minutes: max(1, (words + 199) / 200),
            sections: sections,
            imageURL: post.image.flatMap { RichText.webURL($0, base: nil) },
            published: post.date.flatMap { try? Date($0 + "Z", strategy: .iso8601) }
        )
    }

    /// A guide's tag that names neither its subject nor its level names its topic.
    private static func topic(_ terms: [Post.Term]) -> String? {
        let taken = Set(LearnSubject.allCases.map(\.rawValue) + LearnLevel.allCases.map(\.rawValue) + ["guides", "guide", "article"])
        let tag = terms.first { term in
            term.taxonomy == "post_tag" && term.slug.map { !taken.contains($0.lowercased()) } == true
        }
        return (tag?.name ?? tag?.slug).map { name in
            let name = HTML.decode(name)
            return name.prefix(1).uppercased() + name.dropFirst()
        }
    }
}

/// Collects a post's blocks, with a new section at each Heading 2 of a guide.
private final class PostReader {
    private let title: String
    private let isGuide: Bool

    private var sections: [LearnSection] = []
    private var sectionTitle: String
    private var blocks: [LearnBlock] = []
    /// A "Q:" that waits for its "A:".
    private var question: String?
    /// The heading, of any size, that the reading is under.
    private var lastHeading = ""

    /// The paragraph of each multiple choice question, with the block to show in its place.
    private var quizzes: [ObjectIdentifier: LearnBlock] = [:]
    /// What the quizzes have taken over: their lists of options, and the answers.
    private var usedByQuiz: Set<ObjectIdentifier> = []

    init(title: String, isGuide: Bool) {
        self.title = title
        self.isGuide = isGuide
        sectionTitle = title
    }

    func sections(of body: HTMLElement) -> [LearnSection] {
        if isGuide { findQuizzes(in: body) }
        readChildren(of: body)
        closeSection()
        return sections
    }

    private func closeSection() {
        flushQuestion()
        if !blocks.isEmpty { sections.append(LearnSection(title: sectionTitle, blocks: blocks)) }
        blocks = []
    }

    private func add(_ block: LearnBlock) {
        flushQuestion()
        blocks.append(block)
    }

    /// A question that nobody answered is a paragraph.
    private func flushQuestion() {
        if let question { blocks.append(.text(RichText("Q: \(question)"))) }
        question = nil
    }

    // MARK: Multiple choice

    private static let answerKey = Pattern(#"([0-9]+)\s*[.):]\s*([A-Z])\b"#)
    private static let questionNumber = Pattern(#"^\s*([0-9]+)[.)]\s*"#)
    private static let optionLetter = Pattern(#"^\s*([A-Z])[.)]\s+"#)

    private static func isHeading(_ name: String) -> Bool {
        name.count == 2 && name.first == "h" && ("1"..."6").contains(name.last ?? "0")
    }

    private func findQuizzes(in parent: HTMLElement) {
        let children = parent.children
        for (index, child) in children.enumerated() {
            if child.name == "details" { findQuiz(answers: child, before: children[..<index]) }
            findQuizzes(in: child)
        }
    }

    /// Multiple choice is written so that it also reads well on the website: numbered paragraphs, each followed by a
    /// list of options lettered from "A)", and then a Details block with the answers, "1. B · 2. C · 3. A".
    private func findQuiz(answers details: HTMLElement, before: ArraySlice<HTMLElement>) {
        var answers: [Int: Character] = [:]
        for match in PostReader.answerKey.all(in: details.text) {
            if let number = match.groups[1].flatMap({ Int($0) }), let letter = match.groups[2]?.first {
                answers[number] = letter
            }
        }
        guard !answers.isEmpty else { return }
        let start = before.lastIndex { PostReader.isHeading($0.name) || $0.name == "details" }.map { $0 + 1 } ?? before.startIndex
        let lists = before[start...].indices.filter { isOptionList(before[$0]) }
        var found = 0
        for (order, index) in lists.enumerated() where index > before.startIndex && before[index - 1].name == "p" {
            let paragraph = before[index - 1]
            let options = before[index].children
            let number = PostReader.questionNumber.first(in: paragraph.text)?.groups[1].flatMap { Int($0) } ?? order + 1
            guard let letter = answers[number], let correct = options.indices.first(where: { PostReader.letter($0) == letter })
            else { continue }
            quizzes[ObjectIdentifier(paragraph)] = .quiz(LearnQuiz(
                question: rich(paragraph).removing(prefix: PostReader.questionNumber),
                options: options.map { rich($0).removing(prefix: PostReader.optionLetter) },
                correct: correct
            ))
            usedByQuiz.insert(ObjectIdentifier(before[index]))
            found += 1
        }
        if found > 0, found == lists.count { usedByQuiz.insert(ObjectIdentifier(details)) }
    }

    private static func letter(_ index: Int) -> Character? {
        index < 26 ? Character(UnicodeScalar(UInt8(65 + index))) : nil
    }

    private func isOptionList(_ element: HTMLElement) -> Bool {
        let items = element.children
        return element.name == "ul" && items.count >= 2 && items.enumerated().allSatisfy { index, item in
            PostReader.optionLetter.first(in: item.text + " ")?.groups[1]?.first == PostReader.letter(index)
        }
    }

    // MARK: Reading

    private func rich(_ element: HTMLElement) -> RichText { RichText(element, base: WordPressPosts.base) }

    private func readChildren(of parent: HTMLElement) {
        for node in parent.nodes {
            switch node {
            case .element(let element): read(element)
            case .text(let text): addText(RichText(text.collapsed))
            }
        }
    }

    private func read(_ element: HTMLElement) {
        if let quiz = quizzes[ObjectIdentifier(element)] {
            add(quiz)
            return
        }
        if usedByQuiz.contains(ObjectIdentifier(element)) { return }
        switch element.name {
        case let name where PostReader.isHeading(name): readHeading(name, element.text)
        case "p": readParagraph(element)
        case "ul", "ol": readList(element)
        case "svg": readDrawing(element, caption: nil)
        case "blockquote", "pre":
            let text = rich(element)
            if !text.isBlank { add(.quote(text)) }
        case "table": readTable(element)
        case "img": readImage(element, caption: nil)
        case "figure": readFigure(element)
        case "hr": break
        case let name where HTML.unread.contains(name): break
        default: readChildren(of: element)
        }
    }

    private func addText(_ text: RichText) {
        if !text.isBlank { add(.text(text)) }
    }

    private func readHeading(_ name: String, _ text: String) {
        guard !text.isEmpty else { return }
        lastHeading = text
        if isGuide, name == "h2" {
            closeSection()
            sectionTitle = text
        } else {
            add(.heading(text))
        }
    }

    private func readParagraph(_ element: HTMLElement) {
        element.all("img").forEach { readImage($0, caption: nil) }
        let text = element.text
        if isGuide {
            if text.hasPrefix("A:"), let question {
                blocks.append(.check(question: question, answer: String(text.dropFirst(2)).trimmed))
                self.question = nil
                return
            }
            if text.hasPrefix("Q:") {
                flushQuestion()
                question = String(text.dropFirst(2)).trimmed
                return
            }
            if let diagram = orbitals(text) {
                add(.orbitals(diagram))
                return
            }
        }
        addText(rich(element))
    }

    /// "[orbitals] O | Oxygen | 1s2 2s2 2p4 | two unpaired electrons". Anything else stays text.
    private func orbitals(_ text: String) -> OrbitalDiagram? {
        guard text.hasPrefix("[orbitals]") else { return nil }
        let cells = text.dropFirst(10).split(separator: "|", omittingEmptySubsequences: false).map { String($0).trimmed }
        guard cells.count >= 3, !OrbitalFill.parse(cells[2]).isEmpty else { return nil }
        return OrbitalDiagram(symbol: cells[0], name: cells[1], configuration: cells[2], note: cells.count > 3 ? cells[3] : nil)
    }

    private func readList(_ element: HTMLElement) {
        let items = element.children.filter { $0.name == "li" }
        if isGuide, element.name == "ul", lastHeading.lowercased() == "ask atomic" {
            // Written in quotes, so that they read as something to type on the website.
            let marks = CharacterSet(charactersIn: "“”\" ")
            let questions = items.map { $0.text.trimmingCharacters(in: marks) }.filter { !$0.isEmpty }
            if !questions.isEmpty {
                add(.ask(questions))
                return
            }
        }
        let texts = items.map(rich).filter { !$0.isBlank }
        if !texts.isEmpty { add(.list(texts, isOrdered: element.name == "ol")) }
    }

    private func readDrawing(_ svg: HTMLElement, caption: String?) {
        if let drawing = SVGMarkup.drawing(svg) { add(.drawing(drawing, caption: caption)) }
    }

    private func readFigure(_ element: HTMLElement) {
        let caption = element.first("figcaption")?.text
        let shown = caption?.isEmpty == false ? caption : nil
        let drawings = element.all("svg")
        let images = element.all("img")
        if !drawings.isEmpty {
            drawings.forEach { readDrawing($0, caption: shown) }
        } else if let table = element.first("table") {
            readTable(table)
        } else if !images.isEmpty {
            images.forEach { readImage($0, caption: shown) }
        } else if let link = element.first("a") {
            // An embed: what it shows stays on the website, but where it points is still useful.
            let text = RichText(HTMLElement.wrapping(link), base: WordPressPosts.base)
            addText(text)
        }
    }

    private func readImage(_ element: HTMLElement, caption: String?) {
        guard let url = element["src"].flatMap({ RichText.webURL($0, base: WordPressPosts.base) }) else { return }
        add(.image(url, caption: caption))
    }

    private func readTable(_ element: HTMLElement) {
        let rows = element.all("tr")
            .map { row in row.children.filter { $0.name == "th" || $0.name == "td" }.map(rich) }
            .filter { !$0.isEmpty }
        if !rows.isEmpty { add(.table(rows)) }
    }
}

private extension HTMLElement {
    /// A parent for `element`, so that reading it reads its own tag too.
    static func wrapping(_ element: HTMLElement) -> HTMLElement {
        HTMLElement("p", nodes: [.element(element)])
    }
}
