import Core
import DesignSystem
import Domain
import Localization
import SwiftUI

public struct QuizView: View {
    let viewModel: QuizViewModel

    public init(viewModel: QuizViewModel) { self.viewModel = viewModel }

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

/// Đúng / sai phân biệt bằng icon, viền và chữ VoiceOver, không chỉ bằng màu.
struct QuizOptionButton: View {
    enum Look: Equatable {
        case normal, disabled, selected, sending, correct, wrong
    }

    let title: String
    let look: Look
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                icon
                Text(verbatim: title)
                    .font(.headline)
                    .strikethrough(look == .wrong)
                    .multilineTextAlignment(.center)
            }
            .foregroundStyle(look == .disabled || look == .wrong ? Color.secondary : Color.primary)
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 56, maxHeight: .infinity)
            // background sau nằm dưới: màu trạng thái phủ lên nền thẻ.
            .background(tint?.opacity(0.15) ?? .clear, in: shape)
            .background(Color(.secondarySystemGroupedBackground), in: shape)
            .overlay(shape.strokeBorder(tint ?? Color(.separator), lineWidth: tint == nil ? 1 : 3))
            .contentShape(shape)
        }
        .buttonStyle(QuizOptionStyle())
        .disabled(look != .normal)
        .accessibilityValue(accessibilityText)
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 14) }

    @ViewBuilder private var icon: some View {
        switch look {
        case .sending: ProgressView()
        case .correct: Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
        case .wrong: Image(systemName: "xmark.circle.fill").foregroundStyle(.red)
        case .normal, .disabled, .selected: EmptyView()
        }
    }

    private var tint: Color? {
        switch look {
        case .correct: .green
        case .wrong: .red
        case .selected, .sending: PokeColor.primary
        case .normal, .disabled: nil
        }
    }

    private var accessibilityText: String {
        switch look {
        case .correct: L10n.string("quiz_option_correct")
        case .wrong: L10n.string("quiz_option_wrong")
        case .sending: L10n.string("quiz_option_sending")
        case .normal, .disabled, .selected: ""
        }
    }
}

/// `.plain` làm mờ nút bị khóa, đáp án đúng / sai sẽ khó thấy: tự vẽ, màu do `Look` quyết.
private struct QuizOptionStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.6 : 1)
    }
}

/// Bóng đen, rồi mờ dần sang ảnh màu. Nền luôn sáng: bóng đen phải thấy được cả ở dark mode.
struct QuizImage: View {
    let silhouette: URL
    let reveal: URL?
    /// Chỉ có sau khi lộ đáp án.
    let name: String?

    /// Đổi giá trị → AsyncImage tải lại.
    @State private var attempt = 0

    var body: some View {
        ZStack {
            AsyncImage(url: silhouette) { phase in
                switch phase {
                case .success(let image): image.resizable().scaledToFit().opacity(reveal == nil ? 1 : 0)
                case .failure:
                    // Không thấy bóng đen thì không chơi được: cho tải lại.
                    if reveal == nil {
                        Button(L10n.string("ui_retry")) { attempt += 1 }.buttonStyle(.borderedProminent)
                    }
                default: ProgressView()
                }
            }
            .id(attempt)
            if let reveal {
                AsyncImage(url: reveal, transaction: Transaction(animation: .easeIn(duration: 0.4))) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFit().transition(.opacity)
                    } else if phase.error != nil {
                        Image(systemName: "photo").font(.largeTitle).foregroundStyle(.gray)
                    } else {
                        ProgressView()
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: 280)
        .aspectRatio(1, contentMode: .fit)
        .background(Color(white: 0.95), in: RoundedRectangle(cornerRadius: 20))
        .environment(\.colorScheme, .light)  // vòng quay / nút trên nền sáng
        .accessibilityElement(children: .contain)
        .accessibilityLabel(name ?? L10n.string("quiz_silhouette"))
        .accessibilityAddTraits(.isImage)
    }
}

struct QuizDailyLimitContent: View {
    let resetsAt: Date
    let reload: () -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let remaining = max(0, resetsAt.timeIntervalSince(context.date))
            ScrollView {
                ContentUnavailableView {
                    Label(L10n.string("quiz_daily_limit_title"), systemImage: "clock")
                } description: {
                    Text(L10n.string("quiz_daily_limit_text"))
                    Text(L10n.string("quiz_countdown", Self.countdown(remaining)))
                        .font(.title3.bold().monospacedDigit())
                        .accessibilityIdentifier("quiz_countdown")
                } actions: {
                    // Hết đếm ngược mà vẫn ở đây (mất mạng, đồng hồ lệch): tải tay.
                    if remaining <= 0 {
                        Button(L10n.string("quiz_reload"), action: reload).pokeProminentButton()
                    }
                }
                .containerRelativeFrame(.vertical)
            }
        }
    }

    /// "05:00:09".
    nonisolated static func countdown(_ seconds: TimeInterval) -> String {
        Duration.seconds(seconds.rounded(.up))
            .formatted(.time(pattern: .hourMinuteSecond(padHourToLength: 2)))
    }
}

struct QuizEmptyContent: View {
    var body: some View {
        ScrollView {
            ContentUnavailableView(
                L10n.string("quiz_no_quiz_title"), systemImage: "questionmark.circle",
                description: Text(L10n.string("quiz_no_quiz_text"))
            )
            .containerRelativeFrame(.vertical)
        }
    }
}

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
