import Testing
import Types

@testable import Navigation

@MainActor private func makeRouter(onboarded: Bool = true, loggedIn: Bool = true) -> Router {
    Router(
        isLoggedIn: { loggedIn }, isOnboardingCompleted: { onboarded }, isFeatureEnabled: { _ in true })
}

@Test("tab roots and every route map to a screen name")
@MainActor func screenNames() {
    let router = makeRouter()
    #expect(router.visibleScreen.screen == .home)
    router.selectedTab = .explore
    #expect(router.visibleScreen.screen.rawValue == "explore")
    router.selectedTab = .favourite
    #expect(router.visibleScreen.screen == .favourite)
    router.selectedTab = .me
    #expect(router.visibleScreen.screen == .me)
    router.push(.sessions)
    #expect(router.visibleScreen.screen == .sessions)
    router.open(.init(tab: .me, routes: [.credit]))
    #expect(router.visibleScreen.screen.rawValue == "credit")
    router.push(.creditHistory)
    #expect(router.visibleScreen.screen.rawValue == "credit_history")
    router.push(.transactions)
    #expect(router.visibleScreen.screen.rawValue == "transactions")
    router.open(.init(tab: .me, routes: [.credit]))
    #expect(router.visibleScreen.screen.rawValue == "credit")
    router.push(.subscription)
    #expect(router.visibleScreen.screen.rawValue == "subscription")
    router.push(.appearance)
    #expect(router.visibleScreen.screen.rawValue == "appearance")
    router.open(.init(tab: .home, routes: [.chatbot]))
    #expect(router.visibleScreen.screen.rawValue == "chatbot")
    router.show(.details(pokemonId: 25), in: .home)
    #expect(router.visibleScreen.screen == .details)
    #expect(router.visibleScreen.pokemonId == 25)
}

@Test("onboarding covers everything and the login sheet covers the tab")
@MainActor func covers() {
    #expect(makeRouter(onboarded: false).visibleScreen.screen == .onboarding)
    let router = makeRouter(loggedIn: false)
    router.show(.details(pokemonId: 25), in: .home)
    #expect(router.visibleScreen.screen == .login)
    router.loginDismissed()
    #expect(router.visibleScreen.screen == .home)
}

@Test("the same screen name in another tab or deeper in the stack is a different appearance")
@MainActor func appearances() {
    let router = makeRouter()
    router.show(.details(pokemonId: 25), in: .home)
    let first = router.visibleScreen
    router.push(.details(pokemonId: 25))
    #expect(router.visibleScreen != first)
    router.homePath.removeLast()
    #expect(router.visibleScreen == first)
    router.show(.details(pokemonId: 25), in: .favourite)
    #expect(router.visibleScreen != first)
}
