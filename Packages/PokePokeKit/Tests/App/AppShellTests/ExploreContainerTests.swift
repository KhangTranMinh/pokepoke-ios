import FeatureExplore
import Foundation
import TestSupport
import Testing
import Types

@testable import AppShell
@testable import Navigation

private let card = ExploreCard(id: "quiz", route: .creditHistory, systemImage: "questionmark.circle")

@MainActor private func container(enabled: Bool, loggedIn: Bool = false) throws -> AppContainer {
    try makeContainer(
        onboarded: true, loggedIn: loggedIn,
        featureFlags: FakeFeatureFlagsRepository(cached: ["credit_balance": enabled]),
        exploreCards: [card])
}

@MainActor private func openExplore(_ container: AppContainer) throws {
    container.links.open(try #require(URL(string: "pokepoke-dev://explore")))
}

@Suite("Container Explore tab (api.md §22)")
@MainActor struct ContainerExploreTests {
    @Test("the explore deeplink opens the tab without login", arguments: [true, false])
    func deeplink(loggedIn: Bool) throws {
        let container = try container(enabled: true, loggedIn: loggedIn)
        try openExplore(container)
        #expect(container.router.selectedTab == .explore)
        #expect(container.router.explorePath.isEmpty)
        #expect(!container.router.isLoginPresented)
        #expect(!container.router.isFeaturePausedPresented)
        #expect(container.router.visibleScreen.screen.rawValue == "explore")
    }

    @Test("with no card the explore deeplink goes Home and says the feature is paused")
    func deeplinkWhenHidden() throws {
        let container = try container(enabled: false)
        container.router.selectedTab = .me
        try openExplore(container)
        #expect(container.router.selectedTab == .home)
        #expect(container.router.isFeaturePausedPresented)
        #expect(!container.router.isLoginPresented)
    }

    @Test("an explore deeplink before onboarding waits for it")
    func deeplinkBeforeOnboarding() throws {
        let container = try makeContainer(
            onboarded: false, loggedIn: false,
            featureFlags: FakeFeatureFlagsRepository(cached: ["credit_balance": true]), exploreCards: [card])
        try openExplore(container)
        #expect(container.router.selectedTab == .home)
        container.makeOnboardingViewModel().finish()
        #expect(container.router.selectedTab == .explore)
    }

    @Test("the tab hidden while the user is on it sends them Home without an alert")
    func hiddenWhileOnIt() throws {
        let container = try container(enabled: true)
        try openExplore(container)
        container.featureFlags.setOverride(false, for: .creditBalance)
        #expect(!container.explore.isVisible)
        #expect(container.router.selectedTab == .home)
        #expect(!container.router.isFeaturePausedPresented)
    }

    @Test("the tab hidden while another tab is shown keeps that tab")
    func hiddenElsewhere() throws {
        let container = try container(enabled: true)
        container.router.selectedTab = .me
        container.featureFlags.setOverride(false, for: .creditBalance)
        #expect(container.router.selectedTab == .me)
    }

    @Test("tapping the card logged out, then logging in, opens the destination")
    func loginThenDestination() async throws {
        let auth = FakeAuthRepository()
        auth.loginResult = .success(Fixtures.session())
        let container = try makeContainer(
            onboarded: true, loggedIn: false, auth: auth,
            featureFlags: FakeFeatureFlagsRepository(cached: ["credit_balance": true]), exploreCards: [card])
        try openExplore(container)
        container.explore.open(card)
        #expect(container.router.isLoginPresented)
        try await container.session.login(googleIdToken: "g")
        container.router.loginSucceeded()
        await container.router.pendingNavigation?.value
        #expect(container.router.selectedTab == .explore)
        #expect(container.router.explorePath == [.creditHistory])
    }

    @Test("a destination that needs login, on a hidden tab, asks for login before judging the flags")
    func hiddenTabNeedsLogin() throws {
        let container = try container(enabled: false)
        container.router.open(.init(tab: .explore, routes: [.creditHistory]))
        #expect(container.router.isLoginPresented)
        #expect(container.router.selectedTab == .home)
        #expect(!container.router.isFeaturePausedPresented)
    }
}
