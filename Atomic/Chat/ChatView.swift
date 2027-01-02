import AtomicCore
import SwiftUI

extension View {
    /// The place of Ask Atomic's chat: beside the app where there is room, and otherwise a sheet over it.
    func askAtomicPanel() -> some View { modifier(ChatPanel()) }
}

private struct ChatPanel: ViewModifier {
    @Environment(ChatStore.self) private var chat
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var size
    #endif

    private var isBeside: Bool {
        #if os(iOS)
        size == .regular
        #else
        true
        #endif
    }

    private func isShown(beside: Bool) -> Binding<Bool> {
        Binding { chat.isShown && isBeside == beside } set: { if isBeside == beside { chat.isShown = $0 } }
    }

    func body(content: Content) -> some View {
        content
            .inspector(isPresented: isShown(beside: true)) {
                ChatView()
                    // The column exists before it is opened, where VoiceOver would find it.
                    .accessibilityHidden(!chat.isShown)
                    .inspectorColumnWidth(min: 320, ideal: 380, max: 480)
            }
            .sheet(isPresented: isShown(beside: false)) {
                ChatView().presentationDetents([.large]).presentationDragIndicator(.visible)
            }
            .onChange(of: isBeside, initial: true) { chat.coversApp = !isBeside }
    }
}

private struct ChatView: View {
    @Environment(ChatStore.self) private var chat
    @State private var isShowingHistory = false

    var body: some View {
        SheetPage {
            Button { chat.isShown = false } label: { Label(L("ios_close"), systemImage: "xmark") }
                .accessibilityIdentifier("chat-close")
        } title: {
            HStack(spacing: 6) {
                Icon("ic_ai_mascot", size: 22, relativeTo: .headline).foregroundStyle(Color.accentColor)
                Text(L("ask_atomic")).font(.headline)
            }
            .accessibilityElement(children: .combine)
        } trailing: {
            HStack(spacing: 12) {
                Button { isShowingHistory.toggle() } label: { Label(L("ai_chat_history_title"), image: "ic_history") }
                Button {
                    isShowingHistory = false
                    Task { await chat.startNew() }
                } label: {
                    Label(L("ai_new_chat"), image: "ic_add")
                }
                .disabled(chat.isAnswering)
            }
        } content: {
            Group {
                if isShowingHistory { ChatHistory { isShowingHistory = false } } else { Conversation() }
            }
            .background(Color(platform: .pageBackground))
        }
        .labelStyle(.iconOnly)
        // Not when this appears: a Mac makes the column before it is shown.
        .onChange(of: chat.isShown, initial: true) { if chat.isShown { chat.openIfRestored() } }
        #if os(macOS)
        .buttonStyle(.borderless)
        #endif
    }
}

private struct Conversation: View {
    @Environment(ChatStore.self) private var chat
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    private static let waiting = "waiting"

    var body: some View {
        ScrollViewReader { scroll in
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    ForEach(chat.messages) { message in
                        MessageView(message: message, question: question(before: message)).id(message.id)
                    }
                    if chat.isAnswering { Waiting().id(Self.waiting) }
                }
                .padding(16)
                .frame(maxWidth: 720)
                .frame(maxWidth: .infinity)
            }
            .labelStyle(.titleAndIcon)
            .scrollDismissesKeyboard(.interactively)
            .bottomBar { ChatInput() }
            .onAppear { scroll.scrollTo(chat.messages.last?.id, anchor: .bottom) }
            // The question stays in sight, at the top, so that a long answer is read from its start.
            .onChange(of: chat.messages.count) {
                guard let asked = chat.messages.last(where: \.isFromUser) else { return }
                withAnimation(reducesMotion ? nil : .smooth) { scroll.scrollTo(asked.id, anchor: .top) }
            }
        }
    }

    private func question(before message: ChatMessage) -> String? {
        guard let index = chat.messages.firstIndex(where: { $0.id == message.id }), index > 0 else { return nil }
        let before = chat.messages[index - 1]
        return before.isFromUser ? before.text : nil
    }
}

/// The mascot sways while it thinks.
private struct Waiting: View {
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @State private var isTilted = false

    var body: some View {
        HStack(spacing: 10) {
            Icon("ic_ai_mascot", size: 28)
                .foregroundStyle(Color.accentColor)
                .rotationEffect(.degrees(isTilted ? 15 : -15))
                .opacity(reducesMotion ? 1 : isTilted ? 1 : 0.7)
            ProgressView().controlSize(.small)
        }
        .onAppear {
            guard !reducesMotion else { return }
            withAnimation(.easeInOut(duration: 0.6).repeatForever()) { isTilted = true }
        }
    }
}

/// The suggestions, what is left of the day's messages, and the field to write in.
private struct ChatInput: View {
    @Environment(ChatStore.self) private var chat
    @State private var text = ""
    @FocusState private var isWriting: Bool

    private var canSend: Bool { !text.allSatisfy(\.isWhitespace) && !chat.isAnswering }

    var body: some View {
        VStack(spacing: 10) {
            if !chat.suggestions.isEmpty && !chat.isAnswering { suggestions }
            GlassGroup {
                VStack(spacing: 8) {
                    allowance
                    HStack(alignment: .bottom, spacing: 8) {
                        TextField(L("ai_hint"), text: $text, axis: .vertical)
                            .textFieldStyle(.plain)
                            .lineLimit(1...4)
                            .focused($isWriting)
                            .submitLabel(.send)
                            .onSubmit(send)
                            // The return key of a field with several lines makes a new line on iOS.
                            .onChange(of: text) { if text.hasSuffix("\n") { send() } }
                            .padding(.vertical, 6)
                            .accessibilityIdentifier("chat-field")
                        Button(action: send) {
                            Icon("ic_send", size: 20)
                                .foregroundStyle(canSend ? Color.onAccent : Color.secondary)
                                .frame(width: 36, height: 36)
                                .background(canSend ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.quaternary), in: .circle)
                                .contentShape(.circle)
                        }
                        .buttonStyle(.plain)
                        .disabled(!canSend)
                        .accessibilityLabel(L("ai_send_question_confirm"))
                        .accessibilityIdentifier("chat-send")
                    }
                }
                .padding(.leading, 16)
                .padding(.trailing, 8)
                .padding(.vertical, 8)
                .fieldSurface()
            }
            .padding(.horizontal, 12)
        }
        .padding(.vertical, 8)
        .frame(maxWidth: 720)
        .frame(maxWidth: .infinity)
        #if os(macOS)
        .onAppear { isWriting = true }
        #endif
    }

    private var suggestions: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            GlassGroup {
                HStack(spacing: 8) {
                    ForEach(chat.suggestions, id: \.self) { question in
                        Button {
                            isWriting = false
                            Task { await chat.send(question) }
                        } label: {
                            Text(question).font(.subheadline.weight(.medium)).lineLimit(1)
                        }
                        .suggestionChip()
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 2)
        }
        .scrollClipDisabled()
    }

    /// Android's three badges: that the chat is a beta, when the messages come back, and how many there are.
    private var allowance: some View {
        HStack(spacing: 6) {
            Text(L("ai_beta_badge")).badge(isStrong: true)
            Spacer(minLength: 0)
            if let (left, limit) = chat.messagesLeft {
                Text(L("ai_limit_reset_badge", ChatStore.midnight)).badge()
                Text(verbatim: "\(left)/\(limit)").badge().accessibilityIdentifier("chat-allowance")
            } else {
                Text(L("ai_limit_unlimited")).badge()
            }
        }
        .padding(.trailing, 4)
    }

    private func send() {
        guard canSend else {
            if text.hasSuffix("\n") { text.removeLast() }
            return
        }
        let question = text
        text = ""
        #if os(iOS)
        isWriting = false
        #endif
        Task { await chat.send(question) }
    }
}

private extension View {
    /// Glass on a phone and an iPad. On a Mac it turns grey over a plain column, so there these are cards.
    func fieldSurface() -> some View {
        #if os(iOS)
        glassSurface(cornerRadius: 26)
        #else
        background(Color(platform: .cardBackground), in: .rect(cornerRadius: 20))
            .overlay { RoundedRectangle(cornerRadius: 20).strokeBorder(Color.primary.opacity(0.12)) }
        #endif
    }

    func suggestionChip() -> some View {
        #if os(iOS)
        glassButton().buttonBorderShape(.capsule)
        #else
        buttonStyle(ChipStyle(isSelected: false))
        #endif
    }
}

private extension Text {
    func badge(isStrong: Bool = false) -> some View {
        font(.caption2.weight(.semibold))
            .foregroundStyle(isStrong ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.secondary))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(isStrong ? AnyShapeStyle(Color.accentColor.opacity(0.15)) : AnyShapeStyle(.quaternary), in: .capsule)
    }
}

private struct ChatHistory: View {
    let close: () -> Void
    @Environment(ChatStore.self) private var chat
    @Environment(AppModel.self) private var model

    var body: some View {
        if !chat.keepsHistory {
            ContentUnavailableView {
                Label { Text(L("ai_history_pro_only")) } icon: { Icon("ic_lock", size: 40) }
            } actions: {
                Button(L("get_pro")) { model.showPro(closing: chat) }.glassButton(isProminent: true)
            }
            .labelStyle(.titleAndIcon)
        } else if chat.history.isEmpty {
            ContentUnavailableView(L("ai_chat_history_none"), image: "ic_history").labelStyle(.titleAndIcon)
        } else {
            List {
                Section(L("ai_chat_history_title")) {
                    ForEach(chat.history) { session in
                        Button {
                            close()
                            Task { await chat.resume(session) }
                        } label: {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(session.title ?? L("ai_new_chat")).font(.headline).lineLimit(1)
                                Text(session.date.formatted(date: .abbreviated, time: .shortened))
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .contextMenu { deleteButton(session) }
                        .swipeActions { deleteButton(session) }
                    }
                }
                .cardRows()
            }
            .scrollContentBackground(.hidden)
        }
    }

    private func deleteButton(_ session: ChatSession) -> some View {
        Button(role: .destructive) { Task { await chat.delete(session) } } label: {
            Label(L("ios_delete"), systemImage: "trash").labelStyle(.titleAndIcon)
        }
    }
}

extension AppModel {
    func showPro(closing chat: ChatStore) {
        chat.leave()
        showPro()
    }
}
