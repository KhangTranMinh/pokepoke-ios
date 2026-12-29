import DesignSystem
import FeatureExplore
import Foundation
import Localization
import TestSupport
import Testing
import Types
import UIKit

@testable import AppShell
@testable import EmbeddedShared
@testable import Navigation

@MainActor private func container(
    rewards: Bool = true, topup: Bool = true, balance: Bool = true, loggedIn: Bool = true, auth: FakeAuthRepository? = nil,
    credit: FakeCreditRepository = FakeCreditRepository()
) throws -> AppContainer {
    try makeContainer(
        onboarded: true, loggedIn: loggedIn, auth: auth,
        featureFlags: FakeFeatureFlagsRepository(
            cached: ["rewards": rewards, "topup": topup, "credit_balance": balance, "quiz": false]),
        credit: credit)
}

@MainActor private func emptyPage() -> EmbeddedPage { EmbeddedPage(controller: UIViewController(), close: {}) }

@MainActor private func open(_ container: AppContainer, _ path: String) throws {
    container.links.open(try #require(URL(string: "pokepoke-dev://\(path)")))
}

@Suite("Container rewards shop (api.md §18, §22)")
@MainActor struct ContainerRewardsTests {
    @Test("the rewards card sits after quiz and follows its flag")
    func card() throws {
        #expect(ExploreCard.all.map(\.id).prefix(2) == ["quiz", "rewards"])
        #expect(try !container(rewards: false).explore.isVisible)
        let container = try container()
        #expect(container.explore.cards.map(\.id) == ["rewards"])
        container.explore.open(try #require(container.explore.cards.first))
        #expect(container.router.explorePath == [.rewards])
    }

    @Test(
        "deeplinks open the page in the Explore tab",
        arguments: [("rewards", Route.rewards), ("rewards/cart", Route.rewardsCart)])
    func deeplink(path: String, route: Route) throws {
        let container = try container()
        try open(container, path)
        #expect(container.router.selectedTab == .explore)
        #expect(container.router.explorePath == [route])
    }

    @Test("flag off: the deeplink goes Home and says the feature is paused")
    func deeplinkFlagOff() throws {
        let container = try container(rewards: false)
        try open(container, "rewards")
        #expect(container.router.selectedTab == .home)
        #expect(container.router.explorePath.isEmpty)
        #expect(container.router.isFeaturePausedPresented)
    }

    @Test("logged out, the card asks for login and then opens the page")
    func loginThenRewards() async throws {
        let auth = FakeAuthRepository()
        auth.loginResult = .success(Fixtures.session())
        let container = try container(loggedIn: false, auth: auth)
        try open(container, "explore")
        container.explore.open(try #require(container.explore.cards.first))
        #expect(container.router.isLoginPresented)
        #expect(container.router.explorePath.isEmpty)
        try await container.session.login(googleIdToken: "g")
        container.router.loginSucceeded()
        await container.router.pendingNavigation?.value
        #expect(container.router.explorePath == [.rewards])
    }

    @Test("the flag turning off while the page is open removes it")
    func flagOffWhileOpen() throws {
        let container = try container()
        try open(container, "rewards")
        container.featureFlags.disable(key: "rewards")
        #expect(container.router.explorePath.isEmpty)
        #expect(container.router.selectedTab == .home)
        #expect(container.router.isFeaturePausedPresented)
    }

    @Test("a session lost on the page removes it and asks for login")
    func sessionLost() async throws {
        let container = try container()
        try open(container, "rewards")
        await container.session.logout()
        #expect(container.router.explorePath.isEmpty)
        #expect(container.router.isLoginPresented)
    }

    @Test("a session lost while the page is not shown does not ask for login")
    func sessionLostElsewhere() async throws {
        let container = try container()
        try open(container, "rewards")
        container.router.selectedTab = .me
        await container.session.logout()
        #expect(container.router.explorePath.isEmpty)
        #expect(!container.router.isLoginPresented)
    }

    @Test("close removes the page, a late close does nothing")
    func close() throws {
        let container = try container()
        try open(container, "rewards")
        let actions = container.makeRewardsPageActions()
        actions.close()
        #expect(container.router.explorePath.isEmpty)
        container.router.show(.credit, in: .explore)
        actions.close()
        #expect(container.router.explorePath == [.credit])
    }

    @Test("top up pushes the Credit page over the page, so Back returns to it")
    func topup() throws {
        let container = try container()
        try open(container, "rewards")
        let actions = container.makeRewardsPageActions()
        actions.openTopup()
        actions.openTopup()
        #expect(container.router.explorePath == [.rewards, .credit])
    }

    @Test("top up with the flag off stays on the page and says so")
    func topupFlagOff() throws {
        let container = try container(topup: false)
        try open(container, "rewards")
        container.makeRewardsPageActions().openTopup()
        #expect(container.router.explorePath == [.rewards])
        #expect(container.router.selectedTab == .explore)
        #expect(container.router.isFeaturePausedPresented)
    }

    @Test("a redemption updates the balance in Me, and closing loads it again")
    func balance() async throws {
        let credit = FakeCreditRepository()
        credit.enqueueBalance(.success(45))
        let container = try container(credit: credit)
        try open(container, "rewards")
        container.makeRewardsPageActions().creditChanged(100)
        #expect(container.me.creditBalance == 100)
        await container.rewardsPageClosed()
        #expect(container.me.creditBalance == 45)
    }

    @Test("closing with the balance flag off loads nothing")
    func closedFlagOff() async throws {
        let credit = FakeCreditRepository()
        let container = try container(balance: false, credit: credit)
        let calls = credit.balanceCalls
        await container.rewardsPageClosed()
        #expect(credit.balanceCalls == calls)
    }

    @Test("the screen builds the page with the real client, the language and its start path")
    func screen() throws {
        let container = try container()
        #expect(container.makeRewardsScreen(startPath: "rewards", make: { _, _, _, _, _ in emptyPage() }) == nil)
        container.httpClient = try makeBackendClient(FakeTransport())
        var built: [String] = []
        let screen = container.makeRewardsScreen(startPath: "rewards/cart") { _, language, startPath, theme, _ in
            built.append("\(language) \(startPath) \(theme == .standard ? "default" : "themed")")
            return emptyPage()
        }
        #expect(built.isEmpty)
        _ = try #require(screen).make()
        #expect(built == ["\(L10n.language) rewards/cart default"])
    }

    @Test("a balance from the page of a previous user is dropped")
    func staleBalance() async throws {
        let auth = FakeAuthRepository(session: Fixtures.session())
        auth.loginResult = .success(Fixtures.session())
        let container = try container(auth: auth)
        let actions = container.makeRewardsPageActions()
        await container.session.logout()
        try await container.session.login(googleIdToken: "g")
        actions.creditChanged(999)
        #expect(container.credit.balance != 999)
    }

    @Test("screen names come only from the page, once per screen shown")
    func screens() throws {
        let container = try container()
        try open(container, "rewards")
        #expect(container.router.visibleScreen.isPending)
        let actions = container.makeRewardsPageActions()
        actions.screenViewed("rewards")
        #expect(container.router.visibleScreen.screen == .rewards)
        #expect(!container.router.visibleScreen.isPending)
        actions.screenViewed("cart")
        #expect(container.router.visibleScreen.screen == .cart)
        actions.screenViewed("home")
        #expect(container.router.visibleScreen.screen == .cart)
        actions.openTopup()
        #expect(container.router.visibleScreen.screen == .credit)
        container.router.explorePath.removeLast()
        #expect(container.router.visibleScreen.screen == .cart)
        actions.close()
        actions.screenViewed("cart")
        try open(container, "rewards")
        #expect(container.router.visibleScreen.isPending)
    }
}
