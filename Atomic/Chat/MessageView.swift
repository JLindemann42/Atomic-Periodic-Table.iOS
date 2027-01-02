import AtomicCore
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

/// A question in its bubble, or an answer beside the mascot with what belongs to it.
struct MessageView: View {
    let message: ChatMessage
    /// What an answer answers, for the shared picture.
    let question: String?

    var body: some View {
        if message.isFromUser {
            Text(message.text)
                .textSelection(.enabled)
                .foregroundStyle(Color.onAccent)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Color.accentColor, in: .rect(cornerRadius: 18))
                .padding(.leading, 44)
                .frame(maxWidth: .infinity, alignment: .trailing)
        } else {
            HStack(alignment: .top, spacing: 10) {
                Icon("ic_ai_mascot", size: 28).foregroundStyle(Color.accentColor)
                answer
            }
        }
    }

    private var answer: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(message.tiles?.filter { $0.at == nil } ?? [], id: \.key) { TileCard(tile: $0) }
            if let quiz = message.quiz {
                if !quiz.lead.isEmpty { ChatTextView(quiz.lead) }
                QuizTurn(quiz: quiz, pick: message.pick)
            } else {
                AnswerPieces(pieces: message.pieces)
            }
            if !message.actions.isEmpty || question != nil { ActionChips(message: message, question: question) }
        }
        .padding(.top, 3)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// An answer in the order it is read, with its tiles and pictures where they belong.
private struct AnswerPieces: View {
    let pieces: [ChatPiece]

    var body: some View {
        // The first picture says what shows them all.
        let first = pieces.firstIndex { !$0.cards.isEmpty }
        ForEach(pieces.indices, id: \.self) { index in
            let piece = pieces[index]
            if !piece.text.isEmpty { ChatTextView(piece.text) }
            ForEach(piece.tiles, id: \.key) { TileCard(tile: $0) }
            if piece.cards.count == 1 {
                PictureCard(card: piece.cards[0], hasOffer: index == first)
            } else if !piece.cards.isEmpty {
                PictureRow(cards: piece.cards, hasOffer: index == first)
            }
        }
    }
}

/// Pictures side by side. They share the width while they fit, and scroll when they do not.
private struct PictureRow: View {
    let cards: [ChatCard]
    let hasOffer: Bool

    var body: some View {
        let count = CGFloat(cards.count)
        let gap: CGFloat = 10
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: gap) {
                ForEach(cards.indices, id: \.self) { index in
                    PictureCard(card: cards[index], hasOffer: hasOffer && index == 0)
                        .containerRelativeFrame(.horizontal) { width, _ in
                            // The next one shows that there is more.
                            max((width - gap * (count - 1)) / count, min(280, width * 0.84))
                        }
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.viewAligned)
        .scrollIndicators(.hidden)
        .accessibilityIdentifier("chat-card-row")
    }
}

/// An answer's text, with its headings and lists.
struct ChatTextView: View {
    private let lines: [ChatText.Line]

    init(_ text: String) { lines = ChatText(text).lines }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(lines.indices, id: \.self) { line(lines[$0]) }
        }
        .textSelection(.enabled)
    }

    @ViewBuilder private func line(_ line: ChatText.Line) -> some View {
        switch line.kind {
        case .gap: Color.clear.frame(height: 4)
        case .heading:
            RichTextView(line.text)
                .font(.headline)
                .foregroundStyle(Color.accentColor)
                .padding(.top, 4)
                .accessibilityAddTraits(.isHeader)
        case .bullet: item("•", line.text)
        case .numbered(let number): item("\(number).", line.text)
        case .tip:
            RichTextView(line.text)
                .font(.callout)
                .padding(10)
                .background(Color.accentColor.opacity(0.1), in: .rect(cornerRadius: 12))
        case .paragraph: RichTextView(line.text)
        }
    }

    private func item(_ mark: String, _ text: RichText) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(verbatim: mark).bold().foregroundStyle(Color.accentColor)
            RichTextView(text)
        }
    }
}

private extension View {
    /// The surface of what stands in an answer.
    func answerCard() -> some View {
        padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(platform: .cardBackground), in: .rect(cornerRadius: 18))
    }
}

/// The element an answer is about. Opens its page.
private struct TileCard: View {
    let tile: ChatTile
    @Environment(AppModel.self) private var model
    @Environment(ChatStore.self) private var chat

    private var category: ElementCategory { ElementCategory(number: tile.atomicNumber) }

    var body: some View {
        Button {
            chat.leave()
            model.request = .element(tile.key)
        } label: {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(verbatim: "\(tile.atomicNumber)").font(.system(size: 11, weight: .semibold)).opacity(0.7)
                    Text(verbatim: tile.symbol)
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .padding(7)
                .frame(width: 64, height: 64)
                .tileSurface(.tile(category), cornerRadius: 14)
                VStack(alignment: .leading, spacing: 5) {
                    Text(tile.name).font(.headline)
                    Text(tile.seriesLabel)
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.tile(category), in: .capsule)
                    if !tile.facts.isEmpty {
                        Text(tile.facts.joined(separator: " · ")).font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
            }
            .answerCard()
            .contentShape(.rect(cornerRadius: 18))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("chat-tile")
    }
}

/// A picture of an answer, which PRO+ shows. Others see that there is one.
private struct PictureCard: View {
    let card: ChatCard
    /// Whether it says what shows it.
    let hasOffer: Bool
    @Environment(Entitlements.self) private var entitlements
    @Environment(AppModel.self) private var model
    @Environment(ChatStore.self) private var chat

    var body: some View {
        if entitlements.hasProPlus {
            CardFace(card: card).accessibilityIdentifier("chat-card")
        } else {
            CardFace(card: card)
                .blur(radius: 9)
                .clipShape(.rect(cornerRadius: 18))
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                .overlay {
                    if hasOffer {
                        VStack(spacing: 10) {
                            Label { Text(L("ai_card_pro_locked")) } icon: { Icon("ic_lock", size: 18) }.font(.headline)
                            Button(L("get_pro_plus_button")) { model.showPro(closing: chat) }.glassButton(isProminent: true)
                        }
                    } else {
                        Icon("ic_lock", size: 18)
                    }
                }
        }
    }
}

private struct CardFace: View {
    let card: ChatCard

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text(card.title).font(.headline)
                if let kind { Text(kind).font(.caption).foregroundStyle(.secondary) }
            }
            ChatChart(chart: card.chart)
        }
        .answerCard()
    }

    /// What the picture shows, where its title only names the element.
    private var kind: String? {
        switch card.chart {
        case .electronShell: label("electron_shell_colon")
        case .crystal: label("crystal_structure")
        case .hazard: label("hazard_diamond")
        case .poisson: label("poissons_ratio")
        case .ionization: label("table_ionization")
        case .isotopes: label("isotopes_title")
        case .abundance: label("abundance_title")
        case .emission: label("emission_spectrum_colon")
        case .trend, .heatMap: nil
        }
    }
}

// MARK: Quiz

/// A question of the quiz with its options, or the score.
private struct QuizTurn: View {
    let quiz: ChatQuiz
    /// Nil until the question has been answered.
    let pick: String?
    @Environment(ChatStore.self) private var chat

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let verdict = quiz.verdict {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Image(systemName: quiz.isRight ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .foregroundStyle(quiz.isRight ? .green : .red)
                    ChatTextView(verdict)
                }
                .font(.subheadline)
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background((quiz.isRight ? Color.green : .red).opacity(0.12), in: .rect(cornerRadius: 12))
            }
            if let question = quiz.question { ask(question) } else { score }
        }
        .answerCard()
    }

    @ViewBuilder private func ask(_ question: String) -> some View {
        HStack {
            Text(L("ai_quiz_card_progress", quiz.done + 1, quiz.total))
            Spacer()
            Text(verbatim: "⚡ \(quiz.xp) XP").monospacedDigit()
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(.secondary)
        ProgressView(value: Double(quiz.done), total: Double(max(quiz.total, 1))).accessibilityHidden(true)
        Text(ElementFormat.formulas(in: question)).font(.headline)
        VStack(spacing: 8) {
            ForEach(quiz.options, id: \.self) { option($0) }
        }
    }

    private func option(_ text: String) -> some View {
        let isRight = pick != nil && text == quiz.answer
        let isWrong = pick == text && !isRight
        return Button { Task { await chat.pick(text) } } label: {
            HStack {
                Text(text).multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                if isRight { Image(systemName: "checkmark") } else if isWrong { Image(systemName: "xmark") }
            }
            .font(.body.weight(.medium))
            .foregroundStyle(isRight || isWrong ? Color.white : .primary)
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .background(
                isRight ? AnyShapeStyle(Color(rgb: 0x2E9E4F)) : isWrong ? AnyShapeStyle(Color(rgb: 0xD64545))
                    : AnyShapeStyle(Color.accentColor.opacity(0.08)),
                in: .rect(cornerRadius: 12)
            )
            .overlay {
                if !isRight && !isWrong { RoundedRectangle(cornerRadius: 12).strokeBorder(Color.primary.opacity(0.08)) }
            }
            .contentShape(.rect(cornerRadius: 12))
            .opacity(pick == nil || isRight || isWrong ? 1 : 0.45)
        }
        .buttonStyle(.plain)
        // Not `disabled`, which would fade the answer that is to be seen.
        .allowsHitTesting(pick == nil)
        .accessibilityIdentifier("chat-option")
    }

    private var score: some View {
        HStack(spacing: 18) {
            ZStack {
                Circle().stroke(.quaternary, lineWidth: 8)
                Circle()
                    .trim(from: 0, to: quiz.share)
                    .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text(verbatim: "\(quiz.correct)/\(quiz.done)").font(.title3.bold()).monospacedDigit()
            }
            .frame(width: 84, height: 84)
            VStack(alignment: .leading, spacing: 4) {
                Text(quiz.share == 1 ? L("ai_quiz_result_perfect") : quiz.share >= 0.6 ? L("ai_quiz_result_great") : L("ai_quiz_result_keep"))
                    .font(.headline)
                Text(L("ai_quiz_card_xp_earned", quiz.xp)).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("chat-score")
    }
}

// MARK: What to do with an answer

private struct ActionChips: View {
    let message: ChatMessage
    let question: String?
    @Environment(ChatStore.self) private var chat
    @Environment(AppModel.self) private var model
    @Environment(Entitlements.self) private var entitlements
    @Environment(\.openURL) private var openURL

    var body: some View {
        FlowLayout(spacing: 8) {
            ForEach(message.actions, id: \.self) { action in
                Button { perform(action) } label: { Text(action.label).lineLimit(1) }.chip()
            }
            if let question, message.quiz == nil, !isDeclined {
                // The words are always there, the picture only with PRO+.
                let picture = AnswerPicture(question: question, message: message, hasCard: entitlements.hasProPlus)
                ShareLink(item: picture, preview: SharePreview(question)) {
                    Label { Text(L("ai_share_image")) } icon: { Icon("ic_share", size: 15) }.labelStyle(.iconOnly)
                }
                .chip()
                .help(L("ai_share_image"))
            }
        }
    }

    private var isDeclined: Bool { message.actions.contains { $0.target == "ReportQuestion" } }

    private func perform(_ action: ChatAction) {
        switch action.target {
        case "ProPage": model.showPro(closing: chat)
        case "ResendQuery":
            if let question = action.args["q"] { Task { await chat.send(question) } }
        case "ReportQuestion":
            let lines = [action.args["q"], "", action.args["lang"], action.args["reason"], AppInfo.version]
            if let mail = Mail.toDeveloper(subject: L("submit_question"), body: lines.compactMap { $0 }.joined(separator: "\n")) {
                openURL(mail)
            }
        case "LearningGames", "Flashcards":
            chat.leave()
            model.showLearn()
        default:
            guard let route = action.route else { return }
            if case .tool(.balancer) = route { model.equation = action.args["equation"] }
            chat.leave()
            model.request = route
        }
    }
}

private extension View {
    func chip() -> some View {
        font(.subheadline.weight(.medium))
            .buttonStyle(.plain)
            .foregroundStyle(Color.accentColor)
            .padding(.horizontal, 12)
            .frame(minHeight: 34)
            .overlay { Capsule().strokeBorder(Color.accentColor.opacity(0.45)) }
            .contentShape(.capsule)
    }
}

extension ChatAction {
    /// The screen that this opens, by the engine's name for it.
    var route: Route? {
        switch target {
        case "ElementInfo": args["key"].map(Route.element) ?? .table(.alloys)
        case "Guide": args["id"].map(Route.entry)
        case "Nuclide": .table(.nuclides)
        case "Emission": .table(.emission)
        case "Constants": .table(.constants)
        case "Equations": .table(.equations)
        case "Poisson": .table(.poisson)
        case "Geology": .table(.geology)
        case "Solubility": .table(.solubility)
        case "Ion": .table(.ionization)
        case "Electrode": .table(.electrochemical)
        case "Ph": .table(.indicators)
        case "Dictionary": .tool(.dictionary)
        case "MolarMassCalc": .tool(.calculator)
        case "UnitConverter": .tool(.units)
        case "IdealGas": .tool(.idealGas)
        case "ReactionBalancer": .tool(.balancer)
        default: nil
        }
    }
}

/// Children side by side, going on to the next line where they no longer fit.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let frames = place(subviews, in: proposal.width ?? .infinity)
        return CGSize(width: frames.map(\.maxX).max() ?? 0, height: frames.map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view, frame) in zip(subviews, place(subviews, in: bounds.width)) {
            view.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: ProposedViewSize(frame.size))
        }
    }

    private func place(_ subviews: Subviews, in width: CGFloat) -> [CGRect] {
        var spot = CGPoint.zero
        var height: CGFloat = 0
        return subviews.map { view in
            var size = view.sizeThatFits(.unspecified)
            size.width = min(size.width, width)
            if spot.x > 0, spot.x + size.width > width {
                spot = CGPoint(x: 0, y: spot.y + height + spacing)
                height = 0
            }
            defer {
                spot.x += size.width + spacing
                height = max(height, size.height)
            }
            return CGRect(origin: spot, size: size)
        }
    }
}

// MARK: Sharing

/// A question and its answer as a picture, drawn when it is shared.
private struct AnswerPicture: Transferable {
    enum Failure: Error { case notDrawn }

    let question: String
    let message: ChatMessage
    let hasCard: Bool

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { try await $0.png() }.suggestedFileName("Atomic.png")
    }

    @MainActor private func png() throws -> Data {
        let renderer = ImageRenderer(content: face.frame(width: 420).environment(\.colorScheme, .light))
        renderer.scale = 3
        let data = NSMutableData()
        guard let image = renderer.cgImage,
              let file = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil)
        else { throw Failure.notDrawn }
        CGImageDestinationAddImage(file, image, nil)
        guard CGImageDestinationFinalize(file) else { throw Failure.notDrawn }
        return data as Data
    }

    @MainActor private var face: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(question)
                .foregroundStyle(Color.onAccent)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Color.accentColor, in: .rect(cornerRadius: 18))
                .frame(maxWidth: .infinity, alignment: .trailing)
            let pieces = message.pieces
            ForEach(pieces.indices, id: \.self) { index in
                if !pieces[index].text.isEmpty { ChatTextView(pieces[index].text) }
                // The spectrum is on the Atomic site, and a drawing does not wait for it.
                if hasCard { pictures(pieces[index].cards.filter { !$0.isRemote }) }
            }
            HStack(spacing: 8) {
                Icon("ic_ai_mascot", size: 20).foregroundStyle(Color.accentColor)
                Text(L("ai_share_footer")).font(.footnote).foregroundStyle(.secondary)
            }
        }
        .padding(20)
        .background(Color(platform: .pageBackground))
    }

    /// Two on each line.
    @MainActor private func pictures(_ cards: [ChatCard]) -> some View {
        ForEach(Array(stride(from: 0, to: cards.count, by: 2)), id: \.self) { start in
            HStack(alignment: .top, spacing: 10) {
                ForEach(start..<min(start + 2, cards.count), id: \.self) { CardFace(card: cards[$0]) }
                // The last of an odd number is as wide as the ones above it.
                if start > 0 && start + 1 == cards.count { Color.clear.frame(maxWidth: .infinity, maxHeight: 0) }
            }
        }
    }
}

private extension ChatCard {
    var isRemote: Bool { if case .emission = chart { true } else { false } }
}
