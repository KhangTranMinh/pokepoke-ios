import AuthDomain
import ChatbotDomain
import CreditDomain
import FavouriteDomain
import FlagDomain
import Foundation
import Navigation
import Synchronization
import TestSupport
import Testing
import Types

@testable import FeatureChatbot

private func intro(balance: Int = 20) -> ChatbotIntro {
    ChatbotIntro(bubbles: [.text("Chào")], suggestions: ["Pikachu hệ gì?"], creditCost: 1, creditBalance: balance)
}

private func reply(
    _ text: String = "Trả lời", context: String = "c1", balance: Int = 19, actions: [ChatbotAction] = [], cost: Int = 1
) -> ChatbotReply {
    ChatbotReply(
        bubbles: [.text(text)], suggestions: actions.isEmpty ? ["Chỉ số Pikachu"] : [], actions: actions,
        context: context, creditCost: cost, creditBalance: balance)
}

private nonisolated final class IDs: Sendable {
    private let next = Mutex(0)
    func make() -> String {
        next.withLock {
            $0 += 1
            return "id-\($0)"
        }
    }
}

@MainActor private struct Setup {
    let repository = FakeChatbotRepository()
    let session: SessionStore
    let credit: CreditStore
    let flags: FeatureFlagsStore
    let router: Router
    let viewModel: ChatbotViewModel

    init(quiz: Bool = true, creditFlag: Bool = true, topup: Bool = false) {
        let session = SessionStore(
            auth: FakeAuthRepository(session: Fixtures.session(), token: "t"),
            favourites: FavouritesStore(repository: FakeFavouritesRepository()))
        let credit = CreditStore(repository: FakeCreditRepository(), userId: { session.session?.userId })
        session.onUserChange = { credit.userChanged() }
        let flags = FeatureFlagsStore(
            repository: FakeFeatureFlagsRepository(cached: ["quiz": quiz, "credit_balance": creditFlag, "topup": topup]))
        let router = Router(
            isLoggedIn: { true }, isOnboardingCompleted: { true }, isFeatureEnabled: { _ in true })
        self.session = session
        self.credit = credit
        self.flags = flags
        self.router = router
        let ids = IDs()
        viewModel = ChatbotViewModel(
            repository: repository, session: session, credit: credit, featureFlags: flags, router: router,
            makeMessageID: { ids.make() })
    }

    func open() async {
        repository.enqueueIntro(.success(intro()))
        await viewModel.start()
    }

    func ask(_ text: String) async {
        viewModel.draft = text
        await viewModel.send()
    }

    func waitForSends(_ count: Int) async {
        while repository.sent.count < count { await Task.yield() }
    }

    var texts: [String] {
        viewModel.messages.map {
            switch $0.content {
            case .user(let text): "me: \(text)"
            case .assistant(let bubbles, _): bubbles.map(\.spokenText).joined(separator: " | ")
            }
        }
    }
}

@Suite("Chatbot (api.md §17)")
@MainActor struct ChatbotViewModelTests {
    @Test("the intro gives the greeting, suggestions, price and balance, loaded once")
    func start() async {
        let test = Setup()
        #expect(test.viewModel.phase == .loading)
        await test.open()
        await test.viewModel.start()
        #expect(test.repository.introLoads == 1)
        #expect(test.viewModel.phase == .ready)
        #expect(test.texts == ["Chào"])
        #expect(test.viewModel.suggestions == ["Pikachu hệ gì?"])
        #expect(test.viewModel.creditCost == 1)
        #expect(test.viewModel.balance == 20)
        #expect(test.viewModel.latestAnswerID == nil)
    }

    @Test("a failed intro can be retried")
    func introFails() async {
        let test = Setup()
        test.repository.enqueueIntro(.failure(.noConnection))
        await test.viewModel.start()
        #expect(test.viewModel.phase == .failed(.noConnection))
        test.repository.enqueueIntro(.success(intro()))
        await test.viewModel.load()
        await test.viewModel.load()  // lần gọi thứ hai dùng kết quả cuối
        #expect(test.viewModel.phase == .ready)
    }

    @Test("a question is trimmed, answered, and the next one carries the context")
    func context() async {
        let test = Setup()
        await test.open()
        test.repository.enqueueReply(.success(reply("một", context: "c1", balance: 19)))
        test.repository.enqueueReply(.success(reply("hai", context: "c2", balance: 18)))
        await test.ask("  Pikachu  \n")
        #expect(test.viewModel.draft.isEmpty)
        #expect(test.viewModel.balance == 19)
        #expect(test.viewModel.latestAnswerID == test.viewModel.messages.last?.id)
        await test.viewModel.send(suggestion: "Chỉ số Pikachu")
        #expect(
            test.repository.sent == [
                .init("id-1", "Pikachu", ""), .init("id-2", "Chỉ số Pikachu", "c1"),
            ])
        #expect(test.texts == ["Chào", "me: Pikachu", "một", "me: Chỉ số Pikachu", "hai"])
        #expect(test.viewModel.balance == 18)
    }

    @Test("retry after an error reuses the id, text and context")
    func retry() async {
        let test = Setup()
        await test.open()
        test.repository.enqueueReply(.failure(.noConnection))
        test.repository.enqueueReply(.success(reply()))
        await test.ask("Pikachu")
        #expect(test.viewModel.sendError == .noConnection)
        #expect(test.viewModel.balance == 20)
        await test.viewModel.retry()
        #expect(test.repository.sent == [.init("id-1", "Pikachu", ""), .init("id-1", "Pikachu", "")])
        #expect(test.viewModel.sendError == nil)
        #expect(test.texts == ["Chào", "me: Pikachu", "Trả lời"])
        await test.viewModel.retry()  // không còn gì để thử lại
        #expect(test.repository.sent.count == 2)
    }

    @Test("a new question after an error gets a new id and drops the unsent one")
    func newQuestionAfterError() async {
        let test = Setup()
        await test.open()
        test.repository.enqueueReply(.failure(.noConnection))
        test.repository.enqueueReply(.success(reply()))
        await test.ask("Pikachu")
        await test.ask("Raichu")
        #expect(test.repository.sent.map(\.messageId) == ["id-1", "id-2"])
        #expect(test.texts == ["Chào", "me: Raichu", "Trả lời"])
    }

    @Test("out of credit: asking again sends the same id and replaces the notice")
    func insufficientCredit() async {
        let test = Setup()
        await test.open()
        test.repository.enqueueReply(
            .success(reply("Bạn đã hết credit", context: "", balance: 0, actions: [.openQuiz], cost: 0)))
        test.repository.enqueueReply(.success(reply("Hệ điện", balance: 9)))
        await test.ask("Pikachu hệ gì")
        #expect(test.viewModel.resendableRow == test.viewModel.messages.last?.id)
        #expect(test.viewModel.suggestions.isEmpty)
        #expect(test.viewModel.visibleActions([.openQuiz, .openTopup]) == [.openQuiz])
        await test.viewModel.resend()
        #expect(test.repository.sent.map(\.messageId) == ["id-1", "id-1"])
        #expect(test.texts == ["Chào", "me: Pikachu hệ gì", "Hệ điện"])
        #expect(test.viewModel.resendableRow == nil)
        #expect(test.viewModel.balance == 9)
    }

    @Test("asking again that fails can still be retried with the same id")
    func resendFails() async {
        let test = Setup()
        await test.open()
        test.repository.enqueueReply(.success(reply(balance: 0, actions: [.openQuiz], cost: 0)))
        test.repository.enqueueReply(.failure(.noConnection))
        test.repository.enqueueReply(.success(reply()))
        await test.ask("Pikachu")
        await test.viewModel.resend()
        #expect(test.viewModel.sendError == .noConnection)
        await test.viewModel.retry()
        #expect(test.repository.sent.map(\.messageId) == ["id-1", "id-1", "id-1"])
        #expect(test.texts == ["Chào", "me: Pikachu", "Trả lời"])
    }

    @Test("1 to 200 code points after trimming")
    func limit() async {
        let test = Setup()
        await test.open()
        #expect(!test.viewModel.canSend)
        test.viewModel.draft = "   "
        #expect(!test.viewModel.canSend)
        test.viewModel.draft = "  " + String(repeating: "a", count: 200) + "  "
        #expect(test.viewModel.draftLength == 200)
        #expect(test.viewModel.canSend)
        test.viewModel.draft = String(repeating: "a", count: 201)
        #expect(!test.viewModel.canSend)
        await test.viewModel.send()
        #expect(test.repository.sent.isEmpty)
        // 101 ký tự nhìn thấy nhưng 202 code point (chữ + dấu rời).
        test.viewModel.draft = String(repeating: "e\u{301}", count: 101)
        #expect(test.viewModel.draft.count == 101)
        #expect(test.viewModel.draftLength == 202)
        #expect(!test.viewModel.canSend)
    }

    @Test("one question in flight: a second send, suggestion or retry is ignored")
    func oneAtATime() async {
        let test = Setup()
        await test.open()
        let gate = Gate()
        test.repository.enqueueReply(.success(reply()), gate: gate)
        test.viewModel.draft = "một"
        let first = Task { await test.viewModel.send() }
        await test.waitForSends(1)
        #expect(test.viewModel.isSending)
        test.viewModel.draft = "hai"
        #expect(!test.viewModel.canSend)
        await test.viewModel.send()
        await test.viewModel.send(suggestion: "ba")
        await test.viewModel.retry()
        await test.viewModel.resend()
        await gate.open()
        await first.value
        #expect(test.repository.sent.count == 1)
        #expect(test.viewModel.draft == "hai")
        #expect(!test.viewModel.isSending)
    }

    @Test("logout while waiting: the late answer and balance are ignored")
    func logoutWhileWaiting() async {
        let test = Setup()
        await test.open()
        let gate = Gate()
        test.repository.enqueueReply(.success(reply()), gate: gate)
        test.viewModel.draft = "Pikachu"
        let sending = Task { await test.viewModel.send() }
        await test.waitForSends(1)
        await test.session.logout()
        await gate.open()
        await sending.value
        #expect(test.texts == ["Chào", "me: Pikachu"])
        #expect(test.credit.balance == nil)
        #expect(test.viewModel.latestAnswerID == nil)
    }

    @Test("the balance is hidden when the credit flag is off, the quiz button when the quiz flag is off")
    func flags() async {
        let test = Setup(quiz: false, creditFlag: false)
        await test.open()
        #expect(test.viewModel.balance == nil)
        #expect(test.viewModel.visibleActions([.openQuiz, .openTopup]).isEmpty)
    }

    @Test("open_topup gets a button when top-up is on and pushes the Credit page on top of the chatbot")
    func topup() async {
        let test = Setup(topup: true)
        await test.open()
        #expect(test.viewModel.visibleActions([.openQuiz, .openTopup]) == [.openQuiz, .openTopup])
        test.router.push(.chatbot)
        test.viewModel.openTopup()
        #expect(test.router.path(test.router.selectedTab) == [.chatbot, .credit])
    }

    @Test("Pokémon and quiz push on top of the chatbot; coming back keeps the conversation")
    func navigation() async {
        let test = Setup()
        await test.open()
        test.router.push(.chatbot)
        test.viewModel.showPokemon(25)
        #expect(test.router.homePath == [.chatbot, .details(pokemonId: 25)])
        test.router.homePath.removeLast()
        test.viewModel.openQuiz()
        #expect(test.router.homePath == [.chatbot, .quiz])
    }
}
