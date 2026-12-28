import ChatbotDomain
import DesignSystem
import Localization
import SwiftUI
import Types

/// Hội thoại + ô nhập. Không biết ViewModel → preview được.
struct ChatbotContent: View {
    struct State {
        var messages: [ChatbotMessage]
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
        var visible: ([ChatbotAction]) -> [ChatbotAction] = { $0 }
        var openQuiz: () -> Void = {}
        var openTopup: () -> Void = {}
        var showPokemon: (Int) -> Void = { _ in }
        var finishedTyping: (Int) -> Void = { _ in }
    }

    @Environment(\.pokeTheme) private var theme
    let state: State
    @Binding var draft: String
    let actions: Actions

    @Environment(\.dynamicTypeSize) private var typeSize

    private static let bottom = "chatbot_bottom"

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
                Text(L10n.string("chatbot_balance", balance)).accessibilityIdentifier("chatbot_balance")
            }
            Text(L10n.string("chatbot_cost", state.creditCost))
        }
        .font(.footnote.monospacedDigit())
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.center)
    }

    @ViewBuilder private func row(_ message: ChatbotMessage) -> some View {
        switch message.content {
        case .user(let text):
            Text(verbatim: text)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .foregroundStyle(theme.onPrimary)
                .background(theme.primary, in: RoundedRectangle(cornerRadius: 18))
                .accessibilityLabel(L10n.string("chatbot_you", text))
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
                        Button(L10n.string("chatbot_play_quiz"), action: actions.openQuiz)
                            .pokeProminentButton()
                            .accessibilityIdentifier("chatbot_play_quiz")
                    case .openTopup:
                        Button(L10n.string("chatbot_topup"), action: actions.openTopup)
                            .pokeProminentButton()
                            .accessibilityIdentifier("chatbot_topup")
                    }
                }
                if state.resendableRow == message.id {
                    Button(L10n.string("chatbot_resend"), action: actions.resend)
                        .buttonStyle(.bordered)
                        .accessibilityIdentifier("chatbot_resend")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func failure(_ error: AppError) -> some View {
        VStack(alignment: .trailing, spacing: 6) {
            Label(L10n.string("chatbot_send_failed"), systemImage: "exclamationmark.circle")
                .font(.footnote.bold())
                .foregroundStyle(.red)
            if error != .cancelled {
                Text(verbatim: error.message).font(.footnote).foregroundStyle(.secondary)
            }
            Button(L10n.string("ui_retry"), action: actions.retry)
                .buttonStyle(.bordered)
                .accessibilityIdentifier("chatbot_retry")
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
                TextField(L10n.string("chatbot_input_hint"), text: $draft, axis: .vertical)
                    .lineLimit(1...(typeSize.isAccessibilitySize ? 2 : 4))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20))
                    .accessibilityIdentifier("chatbot_input")
                Button(action: actions.send) {
                    Image(systemName: "arrow.up.circle.fill").font(.largeTitle)
                }
                .disabled(!state.canSend)
                .accessibilityLabel(L10n.string("chatbot_send"))
                .accessibilityIdentifier("chatbot_send")
            }
            .padding(.horizontal, 16)
            // Chỉ hiện khi gần giới hạn.
            if state.draftLength > ChatbotViewModel.maxLength - 50 {
                Text(verbatim: "\(state.draftLength)/\(ChatbotViewModel.maxLength)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(state.draftLength > ChatbotViewModel.maxLength ? Color.red : Color.secondary)
                    .accessibilityLabel(
                        L10n.string("chatbot_length", state.draftLength, ChatbotViewModel.maxLength)
                    )
                    .accessibilityIdentifier("chatbot_length")
            }
        }
        .padding(.vertical, 8)
        .frame(maxWidth: 700)
        .frame(maxWidth: .infinity)
        .background(.bar)
    }
}
