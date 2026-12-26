import FeatureExplore
import Foundation
import TestSupport
import Testing
import Types

@testable import AppShell
@testable import Navigation

@MainActor private func container(enabled: Bool, loggedIn: Bool = true) throws -> AppContainer {
    try makeContainer(
        onboarded: true, loggedIn: loggedIn, featureFlags: FakeFeatureFlagsRepository(cached: ["quiz": enabled]))
}

@MainActor private func openQuiz(_ container: AppContainer) throws {
    container.links.open(try #require(URL(string: "pokepoke-dev://quiz")))
}

@Suite("Container quiz (api.md §16, §22)")
@MainActor struct ContainerQuizTests {
    @Test("the quiz card appears with the flag and opens the quiz")
    func card() throws {
        #expect(try !container(enabled: false).explore.isVisible)
        let container = try container(enabled: true)
        #expect(container.explore.cards.map(\.id) == ["quiz"])
        container.explore.open(try #require(container.explore.cards.first))
        #expect(container.router.explorePath == [.quiz])
        #expect(container.router.visibleScreen.screen.rawValue == "quiz")
    }

    @Test("the quiz deeplink opens the screen in the Explore tab")
    func deeplink() throws {
        let container = try container(enabled: true)
        try openQuiz(container)
        #expect(container.router.selectedTab == .explore)
        #expect(container.router.explorePath == [.quiz])
    }

    @Test("logged out, the deeplink asks for login first")
    func deeplinkLoggedOut() throws {
        let container = try container(enabled: true, loggedIn: false)
        try openQuiz(container)
        #expect(container.router.isLoginPresented)
        #expect(container.router.explorePath.isEmpty)
    }

    @Test("flag off: the deeplink goes Home and says the feature is paused")
    func deeplinkFlagOff() throws {
        let container = try container(enabled: false)
        try openQuiz(container)
        #expect(container.router.selectedTab == .home)
        #expect(container.router.explorePath.isEmpty)
        #expect(container.router.isFeaturePausedPresented)
    }

    @Test("the flag turning off while on the quiz removes it")
    func flagOffWhileOpen() throws {
        let container = try container(enabled: true)
        try openQuiz(container)
        container.featureFlags.setOverride(false, for: .quiz)
        #expect(container.router.explorePath.isEmpty)
        #expect(container.router.selectedTab == .home)
        #expect(container.router.isFeaturePausedPresented)
    }

    @Test("logout removes the quiz from a tab that is not shown, with the screens above it")
    func logout() async throws {
        let container = try container(enabled: true)
        try openQuiz(container)
        container.router.push(.details(pokemonId: 25))
        container.router.selectedTab = .favourite
        await container.session.logout()
        #expect(container.router.explorePath.isEmpty)
    }
}
