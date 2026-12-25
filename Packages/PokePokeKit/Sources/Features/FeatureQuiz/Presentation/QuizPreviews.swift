import QuizDomain
import SwiftUI

private let previewURL = URL(string: "https://dev.pokepoke-khang.duckdns.org/images/quiz/x.png")

private let previewQuiz = Quiz(
    id: 1, imageURL: previewURL ?? URL(fileURLWithPath: "/"),
    options: [
        QuizOption(id: 1, name: "raichu"), QuizOption(id: 2, name: "pikachu"),
        QuizOption(id: 3, name: "eevee"), QuizOption(id: 4, name: "mr-mime"),
    ],
    attemptsLeft: 1)

private let previewDaily = QuizDaily(limit: 10, used: 4, resetsAt: .distantFuture)

private struct QuizPreview: View {
    let state: QuizContent.State
    var body: some View {
        QuizContent(state: state, choose: { _ in }, retry: {}, next: {}, showPokemon: {})
            .background(Color(.systemGroupedBackground))
    }
}

#Preview("Playing") {
    QuizPreview(state: .init(quiz: previewQuiz, phase: .playing, daily: previewDaily, balance: 30))
}

#Preview("Wrong, retry, dark") {
    QuizPreview(
        state: .init(
            quiz: previewQuiz, phase: .playing, daily: previewDaily, balance: 30, wrongOptionIds: [1])
    )
    .preferredColorScheme(.dark)
}

#Preview("Send failed") {
    QuizPreview(
        state: .init(
            quiz: previewQuiz, phase: .playing, daily: previewDaily, sendError: .noConnection, failedOptionId: 2))
}

#Preview("Correct, large text") {
    QuizPreview(
        state: .init(
            quiz: previewQuiz,
            phase: .result(
                QuizAnswer(
                    verdict: .correct, attemptsLeft: 0, correctOptionId: 2, pokemon: nil, creditEarned: 10,
                    creditBalance: 40, daily: previewDaily),
                chosenOptionId: 2),
            daily: previewDaily, balance: 40)
    )
    .dynamicTypeSize(.accessibility3)
}

#Preview("Daily limit") { QuizDailyLimitContent(resetsAt: Date().addingTimeInterval(5 * 3600), reload: {}) }
#Preview("No quiz dark") { QuizEmptyContent().preferredColorScheme(.dark) }
