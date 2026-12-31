import AtomicCore
import SwiftUI
import WebKit

extension RichText {
    /// - Parameter size: of the text around it, to size what is above or below the line by.
    func attributed(size: CGFloat = 17) -> AttributedString {
        var whole = AttributedString()
        for run in runs {
            var part = AttributedString(run.text)
            var intent: InlinePresentationIntent = []
            if run.style.bold { intent.insert(.stronglyEmphasized) }
            if run.style.italic { intent.insert(.emphasized) }
            if run.style.strikethrough { intent.insert(.strikethrough) }
            if run.style.code { intent.insert(.code) }
            if !intent.isEmpty { part.inlinePresentationIntent = intent }
            if run.style.underline { part.underlineStyle = .single }
            if let link = run.style.link { part.link = link }
            if run.style.script != .normal {
                part.font = .system(size: size * 0.7, weight: run.style.bold ? .bold : .regular)
                part.baselineOffset = run.style.script == .superscript ? size * 0.35 : -size * 0.15
            }
            whole += part
        }
        return whole
    }
}

/// Rich text that grows with the text size the user has set.
struct RichTextView: View {
    let text: RichText
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 17

    init(_ text: RichText) { self.text = text }

    var body: some View { Text(text.attributed(size: size)).fixedSize(horizontal: false, vertical: true) }
}

/// A guide's questions for Ask Atomic, which opens with the answer.
private struct AskBlock: View {
    let questions: [String]
    @Environment(ChatStore.self) private var chat

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(questions, id: \.self) { question in
                Button { chat.open(asking: question) } label: {
                    HStack(spacing: 10) {
                        Icon("ic_ai_mascot", size: 22)
                        Text(question).multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                    }
                    .font(.callout.weight(.medium))
                    .foregroundStyle(Color.accentColor)
                    .padding(12)
                    .background(Color.accentColor.opacity(0.1), in: .rect(cornerRadius: 14))
                    .contentShape(.rect(cornerRadius: 14))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// What a section of a guide or an article is made of.
struct EntryBlocks: View {
    let blocks: [LearnBlock]

    /// The places of the checks, or of the quiz questions, which are numbered.
    private func places(_ isCounted: (LearnBlock) -> Bool) -> [Int] { blocks.indices.filter { isCounted(blocks[$0]) } }

    var body: some View {
        let checks = places { if case .check = $0 { true } else { false } }
        let quizzes = places { if case .quiz = $0 { true } else { false } }
        ForEach(blocks.indices, id: \.self) { index in
            switch blocks[index] {
            case .text(let text): RichTextView(text).lineSpacing(3)
            case .list(let items, let isOrdered): list(items, isOrdered)
            case .quote(let text):
                RichTextView(text)
                    .italic()
                    .padding(.leading, 14)
                    .overlay(alignment: .leading) { Capsule().fill(Color.accentColor).frame(width: 3) }
            case .heading(let text): Text(text).font(.title3.bold()).padding(.top, 4).accessibilityAddTraits(.isHeader)
            case .image(let url, let caption): InlinePicture(url: url, caption: caption)
            case .drawing(let drawing, let caption): DrawingView(drawing: drawing, caption: caption)
            case .table(let rows): TableBlock(rows: rows)
            case .orbitals(let diagram): OrbitalsView(diagram: diagram)
            case .check(let question, let answer):
                CheckCard(
                    question: question, answer: answer, number: (checks.firstIndex(of: index) ?? 0) + 1, count: checks.count
                )
            case .quiz(let quiz):
                QuizCard(quiz: quiz, number: (quizzes.firstIndex(of: index) ?? 0) + 1, count: quizzes.count)
            case .ask(let questions): AskBlock(questions: questions)
            }
        }
    }

    private func list(_ items: [RichText], _ isOrdered: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(items.indices, id: \.self) { index in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(verbatim: isOrdered ? "\(index + 1)." : "•").foregroundStyle(Color.accentColor).bold()
                    RichTextView(items[index])
                }
            }
        }
    }
}

private struct Caption: View {
    let text: String?

    var body: some View {
        if let text { Text(text).font(.caption).foregroundStyle(.secondary) }
    }
}

private struct InlinePicture: View {
    let url: URL
    let caption: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            WebPicture(url: url) { phase in
                switch phase {
                case .success(let image): image.resizable().scaledToFit()
                case .failure: EmptyView()
                default: ProgressView().frame(maxWidth: .infinity, minHeight: 160)
                }
            }
            .clipShape(.rect(cornerRadius: 14))
            .accessibilityLabel(caption ?? "")
            Caption(text: caption)
        }
    }
}

/// One of the guides' illustrations. They are made for a light page, so they keep a light card in the dark too.
private struct DrawingView: View {
    let drawing: SVGDrawing
    let caption: String?
    @State private var isEnlarged = false
    @Environment(\.pageWidth) private var width

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button { isEnlarged = true } label: {
                SVGView(markup: drawing.markup)
                    .aspectRatio(1 / (drawing.ratio ?? 0.6), contentMode: .fit)
                    .padding(6)
                    .background(.white, in: .rect(cornerRadius: 14))
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityElement()
            .accessibilityLabel(drawing.label ?? caption ?? "")
            .accessibilityAddTraits([.isImage, .isButton])
            Caption(text: caption)
        }
        .fullScreenCover(isPresented: $isEnlarged) { enlarged }
    }

    /// The drawing over the whole screen, twice the width of a phone and to be moved and pinched. Its own text is
    /// too small to read between the lines of the page.
    private var enlarged: some View {
        SheetPage {
        } title: {
        } trailing: {
            Button(L("ok")) { isEnlarged = false }.keyboardShortcut(.defaultAction)
        } content: {
            SVGView(markup: drawing.markup, zoom: width.hasTwoParts ? 1 : 2, isMovable: true)
                .background(.white)
                .ignoresSafeArea(edges: .bottom)
        }
        .preferredColorScheme(.light)
    }
}

/// Draws SVG with WebKit. The markup has been through `SVGDrawing`, and nothing in the page may run or load.
private struct SVGView {
    let markup: String
    /// How many times the view's width the drawing is.
    var zoom = 1
    /// True for a drawing on a page of its own, which can be moved and pinched. Otherwise the page around it scrolls.
    var isMovable = false

    @MainActor private func makeView() -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = false
        #if os(macOS)
        let view = StillWebView(frame: .zero, configuration: configuration)
        view.isMovable = isMovable
        view.allowsMagnification = isMovable
        view.setValue(false, forKey: "drawsBackground")
        #else
        let view = WKWebView(frame: .zero, configuration: configuration)
        view.isOpaque = false
        view.backgroundColor = .clear
        view.scrollView.backgroundColor = .clear
        view.scrollView.isScrollEnabled = isMovable
        view.scrollView.contentInsetAdjustmentBehavior = .never
        view.isUserInteractionEnabled = isMovable
        #endif
        // Otherwise the drawing fills its view, whose shape is the drawing's.
        let size = !isMovable ? ""
            : zoom > 1 ? "width: \(zoom * 100)vw !important; height: auto !important; margin-top: 12vh"
            : "width: 100vw !important; height: 100vh !important"
        view.loadHTMLString("""
            <!DOCTYPE html><html><head>
            <meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=6">
            <meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'">
            <style>html, body { margin: 0; height: 100%; font-family: -apple-system, sans-serif } svg { display: block; \(size) }</style>
            </head><body>\(markup)</body></html>
            """, baseURL: nil)
        return view
    }
}

#if os(macOS)
/// Lets clicks and scrolling through to the page it is on, unless it is to be moved itself.
private final class StillWebView: WKWebView {
    var isMovable = false

    override func hitTest(_ point: NSPoint) -> NSView? { isMovable ? super.hitTest(point) : nil }
}

extension SVGView: NSViewRepresentable {
    func makeNSView(context: Context) -> WKWebView { makeView() }
    func updateNSView(_ view: WKWebView, context: Context) {}
}
#else
extension SVGView: UIViewRepresentable {
    func makeUIView(context: Context) -> WKWebView { makeView() }
    func updateUIView(_ view: WKWebView, context: Context) {}
}
#endif

private struct TableBlock: View {
    let rows: [[RichText]]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            Grid(alignment: .topLeading, horizontalSpacing: 18, verticalSpacing: 8) {
                ForEach(rows.indices, id: \.self) { row in
                    if row > 0 { Divider() }
                    GridRow {
                        ForEach(rows[row].indices, id: \.self) { column in
                            Text(rows[row][column].attributed(size: 15))
                                .frame(maxWidth: 220, alignment: .leading)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .font(row == 0 ? .subheadline.bold() : .subheadline)
                }
            }
            .padding(14)
        }
        .background(Color(platform: .secondarySystemBackground), in: .rect(cornerRadius: 14))
    }
}

/// An atom's orbitals as boxes with arrows for the electrons.
private struct OrbitalsView: View {
    let diagram: OrbitalDiagram

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(Array(OrbitalFill.parse(diagram.configuration).enumerated()), id: \.offset) { _, subshell in
                        VStack(spacing: 4) {
                            HStack(spacing: 2) {
                                ForEach(subshell.boxes.indices, id: \.self) { box(subshell.boxes[$0]) }
                            }
                            Text(subshell.label).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            HStack(spacing: 12) {
                Text(diagram.symbol).font(.title2.bold()).foregroundStyle(Color.accentColor)
                VStack(alignment: .leading) {
                    Text(L("learn_reader_title", diagram.name, OrbitalFill.format(diagram.configuration))).font(.subheadline.bold())
                    if let note = diagram.note { Text(note).font(.caption).foregroundStyle(.secondary) }
                }
            }
        }
        .learnCard(Color(platform: .secondarySystemBackground))
        .accessibilityElement(children: .combine)
    }

    /// An orbital with one electron stands out.
    private func box(_ electrons: Int) -> some View {
        let colour = electrons == 1 ? Color.accentColor : Color.secondary
        return Text(verbatim: electrons == 2 ? "↑↓" : electrons == 1 ? "↑" : " ")
            .font(.callout)
            .foregroundStyle(colour)
            .frame(width: 30, height: 30)
            .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(colour, lineWidth: 1) }
    }
}

private struct CheckHeading: View {
    let place: String

    var body: some View {
        HStack {
            Text(L("learn_quick_check")).foregroundStyle(Color.accentColor)
            Spacer()
            Text(place).foregroundStyle(.secondary)
        }
        .font(.caption.weight(.semibold))
    }
}

/// A question to answer in one's head before looking.
private struct CheckCard: View {
    let question: String
    let answer: String
    let number: Int
    let count: Int
    @State private var isAnswered = false
    @State private var isSkipped = false

    var body: some View {
        if !isSkipped {
            VStack(alignment: .leading, spacing: 12) {
                CheckHeading(place: L("learn_card_of", number, count))
                Text(question).font(.headline)
                if isAnswered {
                    Text(answer)
                } else {
                    HStack {
                        Button(L("learn_show_answer")) { withAnimation { isAnswered = true } }.buttonStyle(.borderedProminent)
                        Button(L("learn_skip")) { withAnimation { isSkipped = true } }.buttonStyle(.bordered)
                    }
                    .buttonBorderShape(.capsule)
                }
            }
            .learnCard(Color(platform: .secondarySystemBackground))
        }
    }
}

/// A multiple choice question. A wrong answer leaves the others open to try, without giving away which is right.
private struct QuizCard: View {
    let quiz: LearnQuiz
    let number: Int
    let count: Int
    @State private var chosen: Int?
    @State private var isChecked = false

    private var isSolved: Bool { isChecked && chosen == quiz.correct }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            CheckHeading(place: L("learn_question_of", number, count))
            RichTextView(quiz.question).font(.headline)
            ForEach(quiz.options.indices, id: \.self) { option($0) }
            if isChecked {
                Text(L(isSolved ? "learn_quiz_correct" : "learn_quiz_wrong"))
                    .font(.subheadline.bold())
                    .foregroundStyle(isSolved ? Color.green : .red)
            }
            if !isSolved {
                Button(L("learn_check_answer")) { withAnimation { isChecked = true } }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .disabled(chosen == nil || isChecked)
            }
        }
        .learnCard(Color(platform: .secondarySystemBackground))
    }

    private func option(_ index: Int) -> some View {
        let isChosen = index == chosen
        let colour = !isChosen ? Color.secondary : !isChecked ? .accentColor : isSolved ? .green : .red
        let letter = String(UnicodeScalar(UInt8(ascii: "A") + UInt8(index)))
        return Button {
            withAnimation {
                chosen = index
                isChecked = false
            }
        } label: {
            HStack(spacing: 12) {
                Text(letter)
                    .font(.subheadline.bold())
                    .frame(width: 28, height: 28)
                    .foregroundStyle(isChosen ? Color.onAccent : .primary)
                    .background(isChosen ? AnyShapeStyle(colour) : AnyShapeStyle(.quaternary), in: .circle)
                RichTextView(quiz.options[index]).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .padding(10)
            .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(colour.opacity(isChosen ? 1 : 0.35), lineWidth: isChosen ? 2 : 1) }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(isSolved)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}
