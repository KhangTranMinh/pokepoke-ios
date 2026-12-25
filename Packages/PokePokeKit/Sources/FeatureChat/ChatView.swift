import Core
import DesignSystem
import Domain
import Localization
import SwiftUI

public struct ChatView: View {
    @Bindable var viewModel: ChatViewModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(viewModel: ChatViewModel) { self.viewModel = viewModel }

    /// UI test: không chạy hiệu ứng.
    private var animatesTyping: Bool {
        !reduceMotion && !ProcessInfo.processInfo.arguments.contains("-uitest-reset")
    }

    public var body: some View {
        // ZStack: `.task` gắn vào một view cố định, không chạy lại khi đổi `phase`.
        ZStack { content }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(.systemGroupedBackground))
            .navigationTitle(L10n.string("chat_title"))
            .navigationBarTitleDisplayMode(.inline)
            .task { await viewModel.start() }
            .onChange(of: viewModel.latestAnswerID) { _, id in announceAnswer(id) }
            .onChange(of: viewModel.sendError) { _, error in
                if let error, error != .cancelled {
                    post([L10n.string("chat_send_failed"), error.message])
                }
            }
    }

    @ViewBuilder private var content: some View {
        switch viewModel.phase {
        case .loading:
            ProgressView()
        case .failed(let error):
            ErrorView(error: error) { Task { await viewModel.load() } }
        case .ready:
            ChatContent(
                state: ChatContent.State(
                    messages: viewModel.messages, suggestions: viewModel.suggestions, balance: viewModel.balance,
                    creditCost: viewModel.creditCost, isSending: viewModel.isSending, sendError: viewModel.sendError,
                    resendableRow: viewModel.resendableRow,
                    typingID: animatesTyping ? viewModel.typingID : nil, draftLength: viewModel.draftLength,
                    canSend: viewModel.canSend),
                draft: $viewModel.draft,
                actions: ChatContent.Actions(
                    send: { Task { await viewModel.send() } },
                    suggest: { text in Task { await viewModel.send(suggestion: text) } },
                    retry: { Task { await viewModel.retry() } },
                    resend: { Task { await viewModel.resend() } },
                    visible: viewModel.visibleActions,
                    openQuiz: viewModel.openQuiz,
                    openTopup: viewModel.openTopup,
                    showPokemon: viewModel.showPokemon,
                    finishedTyping: viewModel.finishedTyping))
        }
    }

    private func announceAnswer(_ id: Int?) {
        guard let message = viewModel.messages.first(where: { $0.id == id }),
            case .assistant(let bubbles, _) = message.content
        else { return }
        post([L10n.string("chat_assistant", bubbles.map(\.spokenText).joined(separator: " "))])
    }

    private func post(_ parts: [String]) {
        AccessibilityNotification.Announcement(parts.joined(separator: ". ")).post()
    }
}

/// Hội thoại + ô nhập. Không biết ViewModel → preview được.
struct ChatContent: View {
    struct State {
        var messages: [ChatMessage]
        var suggestions: [String] = []
        var balance: Int?
        var creditCost = 1
        var isSending = false
        var sendError: AppError?
        var resendableRow: Int?
        var typingID: Int?
        var draftLength = 0
        var canSend = false
    }

    struct Actions {
        var send: () -> Void = {}
        var suggest: (String) -> Void = { _ in }
        var retry: () -> Void = {}
        var resend: () -> Void = {}
        var visible: ([ChatAction]) -> [ChatAction] = { $0 }
        var openQuiz: () -> Void = {}
        var openTopup: () -> Void = {}
        var showPokemon: (Int) -> Void = { _ in }
        var finishedTyping: (Int) -> Void = { _ in }
    }

    let state: State
    @Binding var draft: String
    let actions: Actions

    @Environment(\.dynamicTypeSize) private var typeSize

    private static let bottom = "chat_bottom"

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 12) {
                    header
                    ForEach(state.messages) { message in
                        row(message).id(message.id)
                    }
                    if state.isSending { TypingIndicator() }
                    if let error = state.sendError { failure(error) }
                    // Chữ cỡ accessibility: gợi ý nằm trong phần cuộn, thanh dưới chỉ còn ô nhập.
                    if typeSize.isAccessibilitySize, !state.suggestions.isEmpty {
                        VStack(alignment: .leading, spacing: 8) { suggestionButtons }
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    Color.clear.frame(height: 1).id(Self.bottom)
                }
                .padding(16)
                .frame(maxWidth: 700)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom, spacing: 0) { inputBar }
            .onChange(of: state.messages.last?.id) { _, _ in scroll(proxy) }
            .onChange(of: state.isSending) { _, isSending in
                if isSending { withAnimation { proxy.scrollTo(Self.bottom, anchor: .bottom) } }
            }
            .onChange(of: state.sendError) { _, _ in proxy.scrollTo(Self.bottom, anchor: .bottom) }
        }
    }

    /// Câu trả lời mới: đưa câu hỏi lên đầu để đọc từ trên xuống.
    private func scroll(_ proxy: ScrollViewProxy) {
        guard state.messages.count > 1, let last = state.messages.last else { return }
        withAnimation {
            if case .assistant = last.content {
                proxy.scrollTo(state.messages[state.messages.count - 2].id, anchor: .top)
            } else {
                proxy.scrollTo(Self.bottom, anchor: .bottom)
            }
        }
    }

    private var header: some View {
        VStack(spacing: 2) {
            if let balance = state.balance {
                Text(L10n.string("chat_balance", balance)).accessibilityIdentifier("chat_balance")
            }
            Text(L10n.string("chat_cost", state.creditCost))
        }
        .font(.footnote.monospacedDigit())
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.center)
    }

    @ViewBuilder private func row(_ message: ChatMessage) -> some View {
        switch message.content {
        case .user(let text):
            Text(verbatim: text)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .foregroundStyle(PokeColor.onPrimary)
                .background(PokeColor.primary, in: RoundedRectangle(cornerRadius: 18))
                .accessibilityLabel(L10n.string("chat_you", text))
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.leading, 40)
        case .assistant(let bubbles, let offered):
            VStack(alignment: .leading, spacing: 8) {
                AssistantBubbles(
                    bubbles: bubbles, isTyping: state.typingID == message.id, showPokemon: actions.showPokemon
                ) { actions.finishedTyping(message.id) }
                ForEach(actions.visible(offered), id: \.self) { action in
                    switch action {
                    case .openQuiz:
                        Button(L10n.string("chat_play_quiz"), action: actions.openQuiz)
                            .pokeProminentButton()
                            .accessibilityIdentifier("chat_play_quiz")
                    case .openTopup:
                        Button(L10n.string("chat_topup"), action: actions.openTopup)
                            .pokeProminentButton()
                            .accessibilityIdentifier("chat_topup")
                    }
                }
                if state.resendableRow == message.id {
                    Button(L10n.string("chat_resend"), action: actions.resend)
                        .buttonStyle(.bordered)
                        .accessibilityIdentifier("chat_resend")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func failure(_ error: AppError) -> some View {
        VStack(alignment: .trailing, spacing: 6) {
            Label(L10n.string("chat_send_failed"), systemImage: "exclamationmark.circle")
                .font(.footnote.bold())
                .foregroundStyle(.red)
            if error != .cancelled {
                Text(verbatim: error.message).font(.footnote).foregroundStyle(.secondary)
            }
            Button(L10n.string("ui_retry"), action: actions.retry)
                .buttonStyle(.bordered)
                .accessibilityIdentifier("chat_retry")
        }
        .multilineTextAlignment(.trailing)
        .frame(maxWidth: .infinity, alignment: .trailing)
    }

    private var suggestionButtons: some View {
        ForEach(state.suggestions, id: \.self) { suggestion in
            Button {
                actions.suggest(suggestion)
            } label: {
                Text(verbatim: suggestion).font(.subheadline)
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .disabled(state.isSending)
        }
    }

    private var inputBar: some View {
        VStack(spacing: 8) {
            if !typeSize.isAccessibilitySize, !state.suggestions.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) { suggestionButtons }.padding(.horizontal, 16)
                }
            }
            HStack(alignment: .bottom, spacing: 8) {
                TextField(L10n.string("chat_input_hint"), text: $draft, axis: .vertical)
                    .lineLimit(1...(typeSize.isAccessibilitySize ? 2 : 4))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20))
                    .accessibilityIdentifier("chat_input")
                Button(action: actions.send) {
                    Image(systemName: "arrow.up.circle.fill").font(.largeTitle)
                }
                .disabled(!state.canSend)
                .accessibilityLabel(L10n.string("chat_send"))
                .accessibilityIdentifier("chat_send")
            }
            .padding(.horizontal, 16)
            // Chỉ hiện khi gần giới hạn.
            if state.draftLength > ChatViewModel.maxLength - 50 {
                Text(verbatim: "\(state.draftLength)/\(ChatViewModel.maxLength)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(state.draftLength > ChatViewModel.maxLength ? Color.red : Color.secondary)
                    .accessibilityLabel(
                        L10n.string("chat_length", state.draftLength, ChatViewModel.maxLength)
                    )
                    .accessibilityIdentifier("chat_length")
            }
        }
        .padding(.vertical, 8)
        .frame(maxWidth: 700)
        .frame(maxWidth: .infinity)
        .background(.bar)
    }
}

struct TypingIndicator: View {
    var body: some View {
        HStack(spacing: 8) {
            ProgressView()
            Text(L10n.string("chat_typing")).font(.footnote).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Nút nổi mở chat (AppShell đặt ở màn gốc của tab).
public struct ChatButton: View {
    let action: () -> Void

    public init(action: @escaping () -> Void) { self.action = action }

    public var body: some View {
        Button(action: action) {
            Image(systemName: "bubble.left.and.bubble.right.fill")
                .font(.system(size: 22))  // nút cỡ cố định
                .foregroundStyle(PokeColor.onPrimary)
                .frame(width: 56, height: 56)
                .background(PokeColor.primary, in: Circle())
                .shadow(color: .black.opacity(0.25), radius: 4, y: 2)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L10n.string("chat_open_button"))
        .accessibilityShowsLargeContentViewer {
            Label(L10n.string("chat_title"), systemImage: "bubble.left.and.bubble.right.fill")
        }
        .accessibilityIdentifier("chat_button")
    }
}
