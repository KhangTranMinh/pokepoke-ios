import Core
import Foundation
import Navigation
import TestSupport
import Testing

@testable import AppShell
@testable import Navigation

@MainActor private func container(enabled: Bool = true, loggedIn: Bool = true) throws -> AppContainer {
    try makeContainer(
        onboarded: true, loggedIn: loggedIn, featureFlags: FakeFeatureFlagsRepository(cached: ["chatbot": enabled]))
}

@MainActor private func openChat(_ container: AppContainer) throws {
    container.open(try #require(URL(string: "pokepoke-dev://chat")))
}

@Suite("Container chat (api.md §17, §22)")
@MainActor struct ContainerChatTests {
    @Test("the chat deeplink opens the screen in the Home tab")
    func deeplink() throws {
        let container = try container()
        container.router.selectedTab = .me
        try openChat(container)
        #expect(container.router.selectedTab == .home)
        #expect(container.router.homePath == [.chat])
        #expect(container.router.visibleScreen.screen.rawValue == "chat")
    }

    @Test("logged out: the button and the deeplink ask for login, then go straight into the chat", arguments: [true, false])
    func loginThenChat(viaButton: Bool) async throws {
        let auth = FakeAuthRepository()
        auth.loginResult = .success(Fixtures.session())
        let flags = FakeFeatureFlagsRepository(cached: ["chatbot": true])
        flags.enqueue(.success(["chatbot": true]))
        let container = try makeContainer(onboarded: true, loggedIn: false, auth: auth, featureFlags: flags)
        #expect(container.showsChatButton(in: .home))
        if viaButton { container.router.push(.chat) } else { try openChat(container) }
        #expect(container.router.isLoginPresented)
        #expect(container.router.homePath.isEmpty)
        try await container.session.login(googleIdToken: "token")
        container.router.loginSucceeded()
        await container.router.pendingNavigation?.value
        #expect(container.router.homePath == [.chat])
    }

    @Test("flag off: no button, and the deeplink goes Home and says the feature is paused")
    func flagOff() throws {
        let container = try container(enabled: false)
        for tab in AppTab.allCases { #expect(!container.showsChatButton(in: tab)) }
        try openChat(container)
        #expect(container.router.homePath.isEmpty)
        #expect(container.router.isFeaturePausedPresented)
    }

    @Test("the button shows only on the root of a tab")
    func button() throws {
        let container = try container()
        for tab in AppTab.allCases { #expect(container.showsChatButton(in: tab)) }
        container.router.show(.details(pokemonId: 25), in: .home)
        #expect(!container.showsChatButton(in: .home))
        #expect(container.showsChatButton(in: .favourite))
        try openChat(container)
        #expect(!container.showsChatButton(in: .home))
    }

    @Test("the flag turning off while in the chat removes it")
    func flagOffWhileOpen() throws {
        let container = try container()
        try openChat(container)
        container.featureFlags.setOverride(false, for: .chatbot)
        #expect(container.router.homePath.isEmpty)
        #expect(container.router.isFeaturePausedPresented)
    }

    @Test("the conversation survives Details and is dropped after leaving the chat")
    func keepsConversation() throws {
        let container = try container()
        try openChat(container)
        let first = container.currentChatViewModel()
        first.showPokemon(25)
        container.chatOpenChanged()
        container.router.homePath.removeLast()
        #expect(container.currentChatViewModel() === first)
        container.router.homePath = []
        #expect(!container.isChatOpen)
        container.chatOpenChanged()
        #expect(container.currentChatViewModel() !== first)
    }

    @Test("logout removes the chat from a tab that is not shown and drops the conversation")
    func logout() async throws {
        let container = try container()
        try openChat(container)
        let first = container.currentChatViewModel()
        container.router.push(.details(pokemonId: 25))
        container.router.selectedTab = .favourite
        await container.session.logout()
        #expect(container.router.homePath.isEmpty)
        #expect(container.currentChatViewModel() !== first)
    }
}
