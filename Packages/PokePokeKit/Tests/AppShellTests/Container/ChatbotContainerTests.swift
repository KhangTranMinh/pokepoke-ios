import Foundation
import TestSupport
import Testing
import Types

@testable import AppShell
@testable import Navigation

@MainActor private func container(enabled: Bool = true, loggedIn: Bool = true) throws -> AppContainer {
    try makeContainer(
        onboarded: true, loggedIn: loggedIn, featureFlags: FakeFeatureFlagsRepository(cached: ["chatbot": enabled]))
}

@MainActor private func openChatbot(_ container: AppContainer) throws {
    container.links.open(try #require(URL(string: "pokepoke-dev://chatbot")))
}

@Suite("Container chatbot (api.md §17, §22)")
@MainActor struct ContainerChatbotTests {
    @Test("the chatbot deeplink opens the screen in the Home tab")
    func deeplink() throws {
        let container = try container()
        container.router.selectedTab = .me
        try openChatbot(container)
        #expect(container.router.selectedTab == .home)
        #expect(container.router.homePath == [.chatbot])
        #expect(container.router.visibleScreen.screen.rawValue == "chatbot")
    }

    @Test("logged out: the button and the deeplink ask for login, then go straight into the chatbot", arguments: [true, false])
    func loginThenChatbot(viaButton: Bool) async throws {
        let auth = FakeAuthRepository()
        auth.loginResult = .success(Fixtures.session())
        let flags = FakeFeatureFlagsRepository(cached: ["chatbot": true])
        flags.enqueue(.success(["chatbot": true]))
        let container = try makeContainer(onboarded: true, loggedIn: false, auth: auth, featureFlags: flags)
        #expect(container.showsChatbotButton(in: .home))
        if viaButton { container.router.push(.chatbot) } else { try openChatbot(container) }
        #expect(container.router.isLoginPresented)
        #expect(container.router.homePath.isEmpty)
        try await container.session.login(googleIdToken: "token")
        container.router.loginSucceeded()
        await container.router.pendingNavigation?.value
        #expect(container.router.homePath == [.chatbot])
    }

    @Test("flag off: no button, and the deeplink goes Home and says the feature is paused")
    func flagOff() throws {
        let container = try container(enabled: false)
        for tab in AppTab.allCases { #expect(!container.showsChatbotButton(in: tab)) }
        try openChatbot(container)
        #expect(container.router.homePath.isEmpty)
        #expect(container.router.isFeaturePausedPresented)
    }

    @Test("the button shows only on the root of a tab")
    func button() throws {
        let container = try container()
        for tab in AppTab.allCases { #expect(container.showsChatbotButton(in: tab)) }
        container.router.show(.details(pokemonId: 25), in: .home)
        #expect(!container.showsChatbotButton(in: .home))
        #expect(container.showsChatbotButton(in: .favourite))
        try openChatbot(container)
        #expect(!container.showsChatbotButton(in: .home))
    }

    @Test("the flag turning off while in the chatbot removes it")
    func flagOffWhileOpen() throws {
        let container = try container()
        try openChatbot(container)
        container.featureFlags.setOverride(false, for: .chatbot)
        #expect(container.router.homePath.isEmpty)
        #expect(container.router.isFeaturePausedPresented)
    }

    @Test("the conversation survives Details and is dropped after leaving the chatbot")
    func keepsConversation() throws {
        let container = try container()
        try openChatbot(container)
        let first = container.currentChatbotViewModel()
        first.showPokemon(25)
        container.chatbotOpenChanged()
        container.router.homePath.removeLast()
        #expect(container.currentChatbotViewModel() === first)
        container.router.homePath = []
        #expect(!container.isChatbotOpen)
        container.chatbotOpenChanged()
        #expect(container.currentChatbotViewModel() !== first)
    }

    @Test("logout removes the chatbot from a tab that is not shown and drops the conversation")
    func logout() async throws {
        let container = try container()
        try openChatbot(container)
        let first = container.currentChatbotViewModel()
        container.router.push(.details(pokemonId: 25))
        container.router.selectedTab = .favourite
        await container.session.logout()
        #expect(container.router.homePath.isEmpty)
        #expect(container.currentChatbotViewModel() !== first)
    }
}
