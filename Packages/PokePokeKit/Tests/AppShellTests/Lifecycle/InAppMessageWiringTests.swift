import Foundation
import InAppMessageDomain
import Navigation
import Networking
import TestSupport
import Testing
import Types

@testable import AppShell

private func message(link: String? = "quiz") -> InAppMessage {
    InAppMessage(id: "1", title: "t", body: "b", buttonText: "Go", link: link, expiresAt: .distantFuture)
}

@Suite("In-app wiring (api.md §21)")
@MainActor struct InAppMessageWiringTests {
    private func container(
        _ repository: FakeInAppMessageRepository, flag: Bool = true, onboarded: Bool = true,
        isPresenting: @escaping @MainActor () -> Bool = { false }
    ) throws -> AppContainer {
        try makeContainer(
            onboarded: onboarded, loggedIn: true,
            featureFlags: FakeFeatureFlagsRepository(cached: ["inapp_message": flag, "quiz": true, "topup": true]),
            inAppMessage: repository, isPresenting: isPresenting)
    }

    private func open(_ container: AppContainer) async {
        container.lifecycle.enterForeground()
        await settle()
    }

    private func settle() async { try? await Task.sleep(for: .milliseconds(50)) }

    @Test("not over onboarding, login, quiz, rewards, the Credit page, a payment or any sheet")
    func forbidden() async throws {
        let cases: [(String, @MainActor (AppContainer) -> Void)] = [
            ("login", { $0.router.presentLogin() }),
            (
                "quiz",
                {
                    $0.router.show(.quiz, in: .explore); $0.router.selectedTab = .explore
                }
            ),
            ("rewards", { $0.router.show(.rewards, in: .home) }),
            ("credit", { $0.router.show(.credit, in: .home) }),
            ("pause alert", { $0.router.isFeaturePausedPresented = true }),
        ]
        for (name, block) in cases {
            let container = try container(FakeInAppMessageRepository(messages: [message()]))
            block(container)
            await open(container)
            #expect(container.inAppMessage.presented == nil, "\(name)")
        }
        let onboarding = try container(FakeInAppMessageRepository(messages: [message()]), onboarded: false)
        await open(onboarding)
        #expect(onboarding.inAppMessage.presented == nil)
        let sheet = try container(FakeInAppMessageRepository(messages: [message()]), isPresenting: { true })
        await open(sheet)
        #expect(sheet.inAppMessage.presented == nil)
        let free = try container(FakeInAppMessageRepository(messages: [message()]))
        await open(free)
        #expect(free.inAppMessage.presented != nil)
    }

    @Test(
        "the button opens an allowed link like a deeplink, anything else only closes",
        arguments: [
            ("quiz", [Route.quiz]), ("me/sessions", []), ("nope", []),
        ])
    func link(path: String, routes: [Route]) async throws {
        let container = try container(FakeInAppMessageRepository(messages: [message(link: path)]))
        await open(container)
        container.clickInAppMessage()
        #expect(container.inAppMessage.presented == nil)
        #expect(container.router.path(container.router.selectedTab) == routes)
    }

    @Test("a link behind a closed flag pauses like a deeplink")
    func flaggedLink() async throws {
        let container = try container(FakeInAppMessageRepository(messages: [message(link: "chatbot")]))
        await open(container)
        container.clickInAppMessage()
        #expect(container.router.isFeaturePausedPresented)
    }

    @Test("shown is sent even with usage tracking off; signing out closes the message")
    func trackingOffAndSignOut() async throws {
        let repository = FakeInAppMessageRepository(messages: [message()])
        let container = try container(repository)
        container.events.setSharing(false)
        await open(container)
        #expect(repository.sent == [PendingInAppMessageAction(messageId: "1", action: .shown)])
        await container.session.logout()
        #expect(container.inAppMessage.presented == nil)
        #expect(!container.me.showsPromotions)
    }

    @Test("with the flag off the app behaves as before")
    func flagOff() async throws {
        let repository = FakeInAppMessageRepository(messages: [message()])
        let container = try container(repository, flag: false)
        await open(container)
        #expect(repository.messageCalls == 0)
        #expect(!container.me.showsPromotions)
    }

    @Test("any response with X-InApp-Pending: 1 reaches the handler, others do not", arguments: [200, 402])
    func header(status: Int) async throws {
        let pending = CallCounter()
        let transport = FakeTransport()
        transport.on("GET a", .json(status: status, body: "{}", headers: ["X-InApp-Pending": "1"]))
        transport.on("GET b", .json(status: status, body: "{}"))
        let client = HTTPClient(
            baseURL: URL(fileURLWithPath: "/"), transport: transport, headers: { [:] }, token: { nil },
            onUnauthorized: { _ in }, errorRules: serverErrorRules(onInAppMessagePending: { pending.increment() }))
        _ = try await client.sendRaw(HTTPRequest(.get, "a"))
        _ = try await client.sendRaw(HTTPRequest(.get, "b"))
        #expect(pending.value == 1)
    }
}
