import DesignSystem
import Localization
import PokemonDomain
import QuizDomain
import SwiftUI
import Types

/// Đang chơi / đang gửi / đã có kết quả. Không biết ViewModel → preview được.
struct QuizContent: View {
    struct State {
        let quiz: Quiz
        let phase: QuizViewModel.Phase
        var daily: QuizDaily?
        var balance: Int?
        var attemptsLeft = 1
        var wrongOptionIds: Set<Int> = []
        var sendError: AppError?
        var failedOptionId: Int?

        var answer: QuizAnswer? {
            if case .result(let answer, _) = phase { answer } else { nil }
        }

        func look(of option: QuizOption) -> QuizOptionButton.Look {
            switch phase {
            case .submitting(let id) where id == option.id: return .sending
            case .result(let answer, let chosen):
                if option.id == answer.correctOptionId { return .correct }
                if wrongOptionIds.contains(option.id) || (option.id == chosen && answer.verdict == .wrong) {
                    return .wrong
                }
                return .disabled
            default:
                if wrongOptionIds.contains(option.id) { return .wrong }
                if sendError != nil { return option.id == failedOptionId ? .selected : .disabled }
                return phase == .playing ? .normal : .disabled
            }
        }
    }

    let state: State
    let choose: (Int) -> Void
    let retry: () -> Void
    let next: () -> Void
    let showPokemon: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                header
                Text(L10n.string("quiz_question")).font(.title2.bold()).multilineTextAlignment(.center)
                QuizImage(
                    silhouette: state.quiz.imageURL, reveal: state.answer?.pokemon?.imageURL,
                    name: state.answer?.pokemon.map { PokemonFormat.displayName($0.name) })
                if let answer = state.answer { verdict(answer) }
                options
                footer
            }
            .padding(16)
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
    }

    private var header: some View {
        ViewThatFits(in: .horizontal) {
            HStack {
                dailyText
                Spacer()
                balanceText
            }
            VStack(spacing: 4) {
                dailyText
                balanceText
            }
        }
        .font(.subheadline.monospacedDigit())
        .foregroundStyle(.secondary)
    }

    @ViewBuilder private var dailyText: some View {
        if let daily = state.daily {
            Text(L10n.string("quiz_today", daily.used, daily.limit)).accessibilityIdentifier("quiz_daily")
        }
    }

    @ViewBuilder private var balanceText: some View {
        if let balance = state.balance {
            Text(L10n.string("quiz_balance", balance)).accessibilityIdentifier("quiz_balance")
        }
    }

    private func verdict(_ answer: QuizAnswer) -> some View {
        let isCorrect = answer.verdict == .correct
        return VStack(spacing: 4) {
            Label(
                L10n.string(isCorrect ? "quiz_correct" : "quiz_wrong"),
                systemImage: isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill"
            )
            .font(.title3.bold())
            .foregroundStyle(isCorrect ? Color.green : Color.red)
            if let pokemon = answer.pokemon {
                Text(L10n.string("quiz_answer_is", PokemonFormat.displayName(pokemon.name))).font(.headline)
            }
            if answer.creditEarned > 0 {
                Text(L10n.string("quiz_earned", answer.creditEarned)).font(.headline)
            }
        }
        .multilineTextAlignment(.center)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("quiz_verdict")
    }

    private var options: some View {
        // Chữ cỡ accessibility: một cột để tên không bị cắt.
        let columns = Array(
            repeating: GridItem(.flexible(), spacing: 12), count: typeSize.isAccessibilitySize ? 1 : 2)
        return LazyVGrid(columns: columns, spacing: 12) {
            ForEach(state.quiz.options) { option in
                QuizOptionButton(
                    title: PokemonFormat.displayName(option.name), look: state.look(of: option)
                ) { choose(option.id) }
                .accessibilityIdentifier("quiz_option_\(option.id)")
            }
        }
    }

    @ViewBuilder private var footer: some View {
        if state.answer != nil {
            VStack(spacing: 8) {
                Button(action: next) {
                    Text(L10n.string("quiz_next")).frame(maxWidth: .infinity)
                }
                .pokeProminentButton()
                .accessibilityIdentifier("quiz_next")
                if state.answer?.pokemon != nil {
                    Button(action: showPokemon) {
                        Text(L10n.string("quiz_view_pokemon")).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("quiz_view_pokemon")
                }
            }
            .controlSize(.large)
        } else if let error = state.sendError {
            VStack(spacing: 8) {
                Text(verbatim: error.message).foregroundStyle(.secondary).multilineTextAlignment(.center)
                Button(L10n.string("ui_retry"), action: retry)
                    .pokeProminentButton()
                    .controlSize(.large)
                    .accessibilityIdentifier("quiz_retry")
            }
        } else if !state.wrongOptionIds.isEmpty {
            Text(L10n.string("quiz_attempts_left", state.attemptsLeft))
                .font(.headline)
                .accessibilityIdentifier("quiz_attempts")
        }
    }
}
