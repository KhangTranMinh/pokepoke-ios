import DesignSystem
import Localization
import PokemonDomain
import SwiftUI
import Types

public struct QuizView: View {
    @State private var viewModel: QuizViewModel

    public init(viewModel: QuizViewModel) { _viewModel = State(initialValue: viewModel) }

    public var body: some View {
        // ZStack: `.task` gắn vào một view cố định, không chạy lại khi đổi `phase`.
        ZStack { content }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(.systemGroupedBackground))
            .navigationTitle(L10n.string("quiz_title"))
            .navigationBarTitleDisplayMode(.inline)
            .task { await viewModel.start() }
            .task(id: resetsAt) { await viewModel.waitForReset() }
            .onChange(of: viewModel.phase) { _, phase in announce(phase) }
            .onChange(of: viewModel.wrongOptionIds) { old, new in
                // Sai nhưng còn lượt: VoiceOver không tự đọc thay đổi trên nút.
                if viewModel.phase == .playing, new.count > old.count {
                    post([
                        L10n.string("quiz_wrong"), L10n.string("quiz_attempts_left", viewModel.attemptsLeft),
                    ])
                }
            }
    }

    private var resetsAt: Date? {
        if case .dailyLimit(let date) = viewModel.phase { date } else { nil }
    }

    @ViewBuilder private var content: some View {
        switch viewModel.phase {
        case .loading:
            ProgressView()
        case .failed(let error):
            ErrorView(error: error) { Task { await viewModel.load() } }
        case .noQuiz:
            QuizEmptyContent()
        case .dailyLimit(let resetsAt):
            QuizDailyLimitContent(resetsAt: resetsAt) { Task { await viewModel.load() } }
        case .playing, .submitting, .result:
            if let quiz = viewModel.quiz {
                QuizContent(
                    state: QuizContent.State(
                        quiz: quiz, phase: viewModel.phase, daily: viewModel.daily, balance: viewModel.balance,
                        attemptsLeft: viewModel.attemptsLeft, wrongOptionIds: viewModel.wrongOptionIds,
                        sendError: viewModel.sendError, failedOptionId: viewModel.failedOptionId),
                    choose: { id in Task { await viewModel.choose(id) } },
                    retry: { Task { await viewModel.retry() } },
                    next: { Task { await viewModel.next() } },
                    showPokemon: viewModel.showPokemon
                )
                .id(quiz.id)  // câu mới: cuộn về đầu, ảnh không mờ dần từ câu cũ
            }
        }
    }

    private func announce(_ phase: QuizViewModel.Phase) {
        guard case .result(let answer, _) = phase else { return }
        var parts = [L10n.string(answer.verdict == .correct ? "quiz_correct" : "quiz_wrong")]
        if let pokemon = answer.pokemon {
            parts.append(L10n.string("quiz_answer_is", PokemonFormat.displayName(pokemon.name)))
        }
        post(parts)
    }

    private func post(_ parts: [String]) {
        AccessibilityNotification.Announcement(parts.joined(separator: ". ")).post()
    }
}
