import DesignSystem
import Localization
import SwiftUI
import Types

public struct ChatView: View {
    @State private var viewModel: ChatViewModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(viewModel: ChatViewModel) { _viewModel = State(initialValue: viewModel) }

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
