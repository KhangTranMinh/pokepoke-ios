import AuthDomain
import CreditDomain
import FavouriteDomain
import FlagDomain
import Foundation
import Navigation
import QuizDomain
import TestSupport
import Testing
import Types

@testable import FeatureQuiz

private let resetsAt = Date(timeIntervalSince1970: 1_800_000_000)

private func daily(used: Int = 3, resetsAt: Date = resetsAt) -> QuizDaily {
    QuizDaily(limit: 10, used: used, resetsAt: resetsAt)
}

private func quiz(_ id: Int, attemptsLeft: Int = 1, wrong: Set<Int> = []) -> Quiz {
    Quiz(
        id: id, imageURL: URL(fileURLWithPath: "/q\(id).png"),
        options: (1...4).map { QuizOption(id: $0, name: "name-\($0)") }, attemptsLeft: attemptsLeft,
        wrongOptionIds: wrong)
}

private func batch(_ quizzes: [Quiz], used: Int = 3, reason: QuizEmptyReason? = nil, resetsAt: Date = resetsAt)
    -> QuizBatch
{
    QuizBatch(items: quizzes, daily: daily(used: used, resetsAt: resetsAt), emptyReason: reason)
}

private func answer(
    _ verdict: QuizVerdict, attemptsLeft: Int = 0, earned: Int = 0, balance: Int = 30, pokemon: Bool = true
) -> QuizAnswer {
    let revealed = verdict == .correct || verdict == .wrong
    return QuizAnswer(
        verdict: verdict, attemptsLeft: attemptsLeft, correctOptionId: revealed ? 2 : nil,
        pokemon: revealed && pokemon ? Fixtures.summary(25) : nil, creditEarned: earned, creditBalance: balance,
        daily: daily(used: 4))
}

@MainActor private struct Setup {
    let repository = FakeQuizRepository()
    let session: SessionStore
    let credit: CreditStore
    let flags: FeatureFlagsStore
    let router: Router
    let delays = CallRecorder<TimeInterval>()
    let viewModel: QuizViewModel

    init(creditFlag: Bool = true, now: Date = resetsAt.addingTimeInterval(-60)) {
        let session = SessionStore(
            auth: FakeAuthRepository(session: Fixtures.session(), token: "t"),
            favourites: FavouritesStore(repository: FakeFavouritesRepository()))
        let credit = CreditStore(repository: FakeCreditRepository(), userId: { session.session?.userId })
        session.onUserChange = { credit.userChanged() }
        let flags = FeatureFlagsStore(repository: FakeFeatureFlagsRepository(cached: ["credit_balance": creditFlag]))
        let router = Router(
            isLoggedIn: { true }, isOnboardingCompleted: { true }, isFeatureEnabled: { _ in true })
        self.session = session
        self.credit = credit
        self.flags = flags
        self.router = router
        let delays = delays
        viewModel = QuizViewModel(
            repository: repository, session: session, credit: credit, featureFlags: flags, router: router,
            now: { now }, sleep: { delays.record($0) })
    }

    func playing(_ quizzes: [Quiz] = [quiz(1), quiz(2)]) async {
        repository.enqueueBatch(.success(batch(quizzes)))
        await viewModel.load()
    }

    func waitForAnswers(_ count: Int) async {
        while repository.answers.count < count { await Task.yield() }
    }

    func waitForLoads(_ count: Int) async {
        while repository.loads < count { await Task.yield() }
    }
}

@Suite("Quiz (api.md §16)")
@MainActor struct QuizViewModelTests {
    @Test("loading, then the first quiz with its locked options")
    func firstQuiz() async {
        let test = Setup()
        #expect(test.viewModel.phase == .loading)
        await test.playing([quiz(7, wrong: [3])])
        #expect(test.viewModel.phase == .playing)
        #expect(test.viewModel.quiz?.id == 7)
        #expect(test.viewModel.wrongOptionIds == [3])
        #expect(test.viewModel.daily?.used == 3)
        await test.viewModel.choose(3)  // đã khóa
        await test.viewModel.choose(99)  // không thuộc quiz
        #expect(test.repository.answers.isEmpty)
    }

    @Test("start loads once: coming back from Details keeps the question")
    func startOnce() async {
        let test = Setup()
        test.repository.enqueueBatch(.success(batch([quiz(1)])))
        await test.viewModel.start()
        await test.viewModel.start()
        #expect(test.repository.loads == 1)
    }

    @Test("load failure shows the error and retry recovers")
    func loadFailure() async {
        let test = Setup()
        test.repository.enqueueBatch(.failure(.noConnection))
        test.repository.enqueueBatch(.success(batch([quiz(1)])))
        await test.viewModel.load()
        #expect(test.viewModel.phase == .failed(.noConnection))
        await test.viewModel.load()
        #expect(test.viewModel.phase == .playing)
    }

    @Test(
        "empty list: daily limit or no quiz; a missing or unknown reason follows the daily counter",
        arguments: [
            (QuizEmptyReason?.some(.dailyLimit), 10, true), (.some(.noQuiz), 3, false), (nil, 10, true),
            (nil, 3, false), (nil, 11, true),
        ])
    func empty(reason: QuizEmptyReason?, used: Int, isLimit: Bool) async {
        let test = Setup()
        test.repository.enqueueBatch(.success(batch([], used: used, reason: reason)))
        await test.viewModel.load()
        #expect(test.viewModel.phase == (isLimit ? .dailyLimit(resetsAt: resetsAt) : .noQuiz))
    }

    @Test("correct: the answer is shown, balance and daily are replaced, not added to")
    func correct() async {
        let test = Setup()
        await test.playing()
        test.repository.enqueueAnswer(.success(.answered(answer(.correct, earned: 10, balance: 30))))
        await test.viewModel.choose(2)
        #expect(test.viewModel.phase == .result(answer(.correct, earned: 10, balance: 30), chosenOptionId: 2))
        #expect(test.viewModel.balance == 30)
        #expect(test.viewModel.daily?.used == 4)
        await test.viewModel.choose(1)  // đã xong
        #expect(test.repository.answers == [.init(1, 2)])
        await test.viewModel.next()
        #expect(test.viewModel.quiz?.id == 2)
        #expect(test.viewModel.phase == .playing)
    }

    @Test("the balance is hidden while the credit flag is off")
    func creditFlagOff() async {
        let test = Setup(creditFlag: false)
        await test.playing()
        test.repository.enqueueAnswer(.success(.answered(answer(.correct))))
        await test.viewModel.choose(2)
        #expect(test.viewModel.balance == nil)
    }

    @Test("wrong with attempts left locks the option, then wrong reveals the answer")
    func wrongThenWrong() async {
        let test = Setup()
        await test.playing([quiz(1, attemptsLeft: 2)])
        test.repository.enqueueAnswer(.success(.answered(answer(.wrongRetry, attemptsLeft: 1))))
        test.repository.enqueueAnswer(.success(.answered(answer(.wrong))))
        await test.viewModel.choose(1)
        #expect(test.viewModel.phase == .playing)
        #expect(test.viewModel.wrongOptionIds == [1])
        #expect(test.viewModel.attemptsLeft == 1)
        await test.viewModel.choose(1)
        #expect(test.repository.answers.count == 1)
        await test.viewModel.choose(3)
        #expect(test.viewModel.phase == .result(answer(.wrong), chosenOptionId: 3))
    }

    @Test("two quick taps on different options send one request")
    func oneAnswerInFlight() async {
        let test = Setup()
        await test.playing()
        let gate = Gate()
        test.repository.enqueueAnswer(.success(.answered(answer(.correct))), gate: gate)
        let first = Task { await test.viewModel.choose(1) }
        let second = Task { await test.viewModel.choose(2) }
        await test.waitForAnswers(1)
        #expect(test.viewModel.phase == .submitting(optionId: 1))
        await test.viewModel.retry()
        await test.viewModel.next()  // chưa có kết quả thì không bỏ câu
        #expect(test.viewModel.quiz?.id == 1)
        await gate.open()
        await first.value
        await second.value
        #expect(test.repository.answers == [.init(1, 1)])
    }

    @Test("a network error keeps the choice and retry sends the same option")
    func retrySameOption() async {
        let test = Setup()
        await test.playing()
        test.repository.enqueueAnswer(.failure(.noConnection))
        test.repository.enqueueAnswer(.success(.answered(answer(.correct))))
        await test.viewModel.choose(4)
        #expect(test.viewModel.phase == .playing)
        #expect(test.viewModel.sendError == .noConnection)
        #expect(test.viewModel.failedOptionId == 4)
        await test.viewModel.choose(2)  // chỉ được thử lại
        #expect(test.repository.answers.count == 1)
        await test.viewModel.retry()
        #expect(test.repository.answers == [.init(1, 4), .init(1, 4)])
        #expect(test.viewModel.sendError == nil)
        #expect(test.viewModel.phase == .result(answer(.correct), chosenOptionId: 4))
    }

    @Test("a quiz that is gone or already answered is dropped")
    func unavailable() async {
        let test = Setup()
        await test.playing()
        test.repository.enqueueAnswer(.success(.unavailable))
        await test.viewModel.choose(1)
        #expect(test.viewModel.quiz?.id == 2)
        #expect(test.viewModel.phase == .playing)
        #expect(test.repository.loads == 1)
    }

    @Test("dropping the last quiz of the batch loads the next one")
    func unavailableLast() async {
        let test = Setup()
        test.repository.enqueueBatch(.success(batch([quiz(1)])))
        test.repository.enqueueBatch(.success(batch([], reason: .noQuiz)))
        await test.viewModel.load()
        test.repository.enqueueAnswer(.success(.unavailable))
        await test.viewModel.choose(1)
        #expect(test.repository.loads == 2)
        #expect(test.viewModel.phase == .noQuiz)
    }

    @Test("next after the last quiz loads a new batch")
    func nextBatch() async {
        let test = Setup()
        test.repository.enqueueBatch(.success(batch([quiz(1)])))
        test.repository.enqueueBatch(.success(batch([quiz(9)])))
        await test.viewModel.load()
        test.repository.enqueueAnswer(.success(.answered(answer(.correct))))
        await test.viewModel.choose(2)
        await test.viewModel.next()
        #expect(test.viewModel.quiz?.id == 9)
    }

    @Test("an unknown result moves on and still takes the balance")
    func unknownResult() async {
        let test = Setup()
        await test.playing()
        test.repository.enqueueAnswer(.success(.answered(answer(.unknown, balance: 55))))
        await test.viewModel.choose(1)
        #expect(test.viewModel.quiz?.id == 2)
        #expect(test.viewModel.balance == 55)
    }

    @Test("409 daily limit on answer shows the countdown")
    func answerDailyLimit() async {
        let test = Setup()
        await test.playing()
        test.repository.enqueueAnswer(.success(.dailyLimit(resetsAt: resetsAt)))
        await test.viewModel.choose(1)
        #expect(test.viewModel.phase == .dailyLimit(resetsAt: resetsAt))
        #expect(test.viewModel.quiz == nil)
    }

    @Test("the countdown waits for resetsAt, then loads again")
    func countdown() async {
        let test = Setup()
        test.repository.enqueueBatch(.success(batch([], used: 10, reason: .dailyLimit)))
        test.repository.enqueueBatch(.success(batch([quiz(3)], used: 0)))
        await test.viewModel.load()
        await test.viewModel.waitForReset()
        #expect(test.delays.values == [60])
        #expect(test.viewModel.phase == .playing)
    }

    @Test("a device clock that runs ahead reloads only once")
    func clockAhead() async {
        let test = Setup(now: resetsAt.addingTimeInterval(600))
        test.repository.enqueueBatch(.success(batch([], used: 10, reason: .dailyLimit)))
        await test.viewModel.load()
        await test.viewModel.waitForReset()
        await test.viewModel.waitForReset()
        #expect(test.repository.loads == 2)
        #expect(test.delays.values.isEmpty)
        #expect(test.viewModel.phase == .dailyLimit(resetsAt: resetsAt))
    }

    @Test("logging out mid-answer leaves the next user's balance alone")
    func userSwitch() async throws {
        let test = Setup()
        await test.playing()
        let gate = Gate()
        test.repository.enqueueAnswer(.success(.answered(answer(.correct, balance: 999))), gate: gate)
        let task = Task { await test.viewModel.choose(2) }
        await test.waitForAnswers(1)
        await test.session.logout()
        await gate.open()
        await task.value
        #expect(test.credit.balance == nil)
        #expect(test.viewModel.phase == .submitting(optionId: 2))  // màn của user cũ, Router đã gỡ
    }

    @Test("leaving the screen mid-answer still records the current balance of the same user")
    func leaveMidAnswer() async {
        let test = Setup()
        await test.playing()
        let gate = Gate()
        test.repository.enqueueAnswer(.success(.answered(answer(.correct, balance: 45))), gate: gate)
        let task = Task { await test.viewModel.choose(2) }
        await test.waitForAnswers(1)
        task.cancel()
        await gate.open()
        await task.value
        #expect(test.credit.balance == 45)
    }

    @Test("view Pokémon pushes details only after the answer is revealed")
    func showPokemon() async {
        let test = Setup()
        test.router.show(.quiz, in: .explore)
        await test.playing()
        test.viewModel.showPokemon()
        #expect(test.router.explorePath == [.quiz])
        test.repository.enqueueAnswer(.success(.answered(answer(.correct))))
        await test.viewModel.choose(2)
        test.viewModel.showPokemon()
        #expect(test.router.explorePath == [.quiz, .details(pokemonId: 25)])
    }

    @Test("countdown text is hours, minutes and seconds")
    func countdownText() {
        #expect(QuizDailyLimitContent.countdown(5 * 3600 + 9) == "05:00:09")
        #expect(QuizDailyLimitContent.countdown(0) == "00:00:00")
    }
}
