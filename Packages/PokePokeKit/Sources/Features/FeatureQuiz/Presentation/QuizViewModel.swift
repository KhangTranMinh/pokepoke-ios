import AuthDomain
import CreditDomain
import FlagDomain
import Foundation
import Navigation
import Observation
import QuizDomain
import Types
import os

/// Quiz (docs backend): tải một đợt rồi làm lần lượt. Server quyết đúng / sai, lượt và số dư.
@MainActor @Observable
public final class QuizViewModel {
    public enum Phase: Equatable {
        case loading
        case playing
        case submitting(optionId: Int)
        /// Quiz đã xong (`correct` / `wrong`), đáp án đã lộ.
        case result(QuizAnswer, chosenOptionId: Int)
        case dailyLimit(resetsAt: Date)
        case noQuiz
        case failed(AppError)
    }

    public private(set) var phase: Phase = .loading
    /// Câu đang làm (`playing`, `submitting`, `result`).
    public private(set) var quiz: Quiz?
    public private(set) var attemptsLeft = 0
    /// Lựa chọn đã sai của câu đang làm.
    public private(set) var wrongOptionIds: Set<Int> = []
    public private(set) var daily: QuizDaily?
    /// Gửi lỗi: các lựa chọn khóa lại, `retry()` gửi đúng lựa chọn cũ.
    public private(set) var sendError: AppError?
    public private(set) var failedOptionId: Int?

    /// Chỉ hiện số dư khi cờ credit bật (như tab Me).
    public var balance: Int? { featureFlags.isEnabled(.creditBalance) ? credit.balance : nil }

    @ObservationIgnored private let repository: any QuizRepository
    @ObservationIgnored private let session: SessionStore
    private let credit: CreditStore
    private let featureFlags: FeatureFlagsStore
    @ObservationIgnored private let router: Router
    @ObservationIgnored private let now: @Sendable () -> Date
    @ObservationIgnored private let sleep: @Sendable (TimeInterval) async throws -> Void
    /// Màn thuộc về user này; đổi user thì mọi kết quả tới sau bị bỏ.
    @ObservationIgnored private let owner: String?
    @ObservationIgnored private var queue: [Quiz] = []
    @ObservationIgnored private var loadCount = 0
    /// Đã tự tải lại cho mốc này: đồng hồ máy lệch thì không tải lặp.
    @ObservationIgnored private var reloadedReset: Date?
    private let log = Logger(subsystem: "pokepoke", category: "Quiz")

    public init(
        repository: any QuizRepository, session: SessionStore, credit: CreditStore,
        featureFlags: FeatureFlagsStore, router: Router,
        now: @escaping @Sendable () -> Date = Date.init,
        sleep: @escaping @Sendable (TimeInterval) async throws -> Void = { try await Task.sleep(for: .seconds($0)) }
    ) {
        self.repository = repository
        self.session = session
        self.credit = credit
        self.featureFlags = featureFlags
        self.router = router
        self.now = now
        self.sleep = sleep
        owner = session.session?.userId
    }

    private var isOwnerCurrent: Bool { session.session?.userId == owner }

    /// `.task` của màn: chỉ tải lần đầu (quay lại từ Details giữ nguyên câu đang xem).
    public func start() async {
        if featureFlags.isEnabled(.creditBalance) { Task { await credit.refresh() } }
        if phase == .loading { await load() }
    }

    /// Tải đợt mới. Đang đếm ngược thì giữ màn đó cho tới khi có kết quả.
    public func load() async {
        loadCount += 1
        let current = loadCount
        if case .dailyLimit = phase {} else { phase = .loading }
        do throws(AppError) {
            let batch = try await repository.random()
            guard current == loadCount, isOwnerCurrent else { return }
            daily = batch.daily
            queue = batch.items
            if queue.isEmpty { showEmpty(batch) } else { showNext() }
        } catch .cancelled {
        } catch {
            guard current == loadCount, isOwnerCurrent else { return }
            phase = .failed(error)
        }
    }

    private func showEmpty(_ batch: QuizBatch) {
        quiz = nil
        // Server không nói lý do (hoặc lý do lạ) thì suy từ lượt trong ngày.
        let reason = batch.emptyReason ?? (batch.daily.used >= batch.daily.limit ? .dailyLimit : .noQuiz)
        phase = reason == .dailyLimit ? .dailyLimit(resetsAt: batch.daily.resetsAt) : .noQuiz
    }

    private func showNext() {
        let next = queue.removeFirst()
        quiz = next
        attemptsLeft = next.attemptsLeft
        wrongOptionIds = next.wrongOptionIds
        sendError = nil
        failedOptionId = nil
        phase = .playing
    }

    /// Nút "Câu tiếp".
    public func next() async {
        guard case .result = phase else { return }
        await advance()
    }

    /// Sang câu sau (kể cả bỏ câu không làm được); hết đợt thì tải đợt mới.
    private func advance() async {
        if queue.isEmpty {
            quiz = nil
            await load()
        } else {
            showNext()
        }
    }

    /// Một câu trả lời đang gửi tại một thời điểm: `phase` đổi ngay trước `await` nên bấm nhanh hai nút chỉ gửi một.
    public func choose(_ optionId: Int) async {
        guard phase == .playing, sendError == nil, !wrongOptionIds.contains(optionId),
            quiz?.options.contains(where: { $0.id == optionId }) == true
        else { return }
        await send(optionId)
    }

    public func retry() async {
        guard phase == .playing, sendError != nil, let failedOptionId else { return }
        await send(failedOptionId)
    }

    private func send(_ optionId: Int) async {
        guard let quizId = quiz?.id, isOwnerCurrent else { return }
        sendError = nil
        phase = .submitting(optionId: optionId)
        let ticket = credit.ticket()
        do throws(AppError) {
            let outcome = try await repository.answer(quizId: quizId, optionId: optionId)
            // Đăng xuất / đổi user trong lúc chờ: `ticket` đã cũ, không đụng gì nữa.
            guard isOwnerCurrent else { return }
            switch outcome {
            case .answered(let answer):
                credit.update(balance: answer.creditBalance, ticket: ticket)
                await apply(answer, optionId: optionId)
            case .unavailable:
                await advance()
            case .dailyLimit(let resetsAt):
                queue = []
                quiz = nil
                phase = .dailyLimit(resetsAt: resetsAt)
            }
        } catch .cancelled {
            phase = .playing
        } catch {
            guard isOwnerCurrent else { return }
            failedOptionId = optionId
            sendError = error
            phase = .playing
        }
    }

    private func apply(_ answer: QuizAnswer, optionId: Int) async {
        daily = answer.daily
        attemptsLeft = answer.attemptsLeft
        switch answer.verdict {
        case .correct, .wrong:
            phase = .result(answer, chosenOptionId: optionId)
        case .wrongRetry:
            wrongOptionIds.insert(optionId)
            phase = .playing
        case .unknown:
            log.error("quiz: result lạ, bỏ câu \(self.quiz?.id ?? 0)")
            await advance()
        }
    }

    /// Màn đếm ngược gọi: chờ tới `resetsAt` rồi tải lại đúng một lần cho mốc đó.
    /// Đồng hồ máy chạy nhanh (server vẫn báo hết lượt) thì dừng ở đó, người dùng tự bấm tải lại.
    public func waitForReset() async {
        guard case .dailyLimit(let resetsAt) = phase else { return }
        let delay = resetsAt.timeIntervalSince(now())
        if delay > 0 {
            do { try await sleep(delay) } catch { return }
        }
        guard phase == .dailyLimit(resetsAt: resetsAt), reloadedReset != resetsAt else { return }
        reloadedReset = resetsAt
        await load()
    }

    /// "Xem Pokémon": chỉ có sau khi đáp án đã lộ.
    public func showPokemon() {
        guard case .result(let answer, _) = phase, let pokemon = answer.pokemon else { return }
        router.push(.details(pokemonId: pokemon.id))
    }
}
