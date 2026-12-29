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
    collection: Bool = true, loggedIn: Bool = true, auth: FakeAuthRepository? = nil
) throws -> AppContainer {
    try makeContainer(
        onboarded: true, loggedIn: loggedIn, auth: auth,
        featureFlags: FakeFeatureFlagsRepository(
            cached: ["collection": collection, "rewards": false, "quiz": false, "credit_balance": true]))
}

@MainActor private func emptyPage() -> EmbeddedPage { EmbeddedPage(controller: UIViewController(), close: {}) }

@MainActor private func open(_ container: AppContainer, _ path: String) throws {
    container.links.open(try #require(URL(string: "pokepoke-dev://\(path)")))
}

@Suite("Container card collection (api.md §18.4)")
@MainActor struct ContainerCollectionTests {
    @Test("the collection card sits after the rewards card and follows its flag")
    func card() throws {
        #expect(ExploreCard.all.map(\.id) == ["quiz", "rewards", "collection"])
        #expect(try !container(collection: false).explore.isVisible)
        let container = try container()
        #expect(container.explore.cards.map(\.id) == ["collection"])
        container.explore.open(try #require(container.explore.cards.first))
        #expect(container.router.explorePath == [.collection])
    }

    @Test("the deeplink opens the page in the Explore tab")
    func deeplink() throws {
        let container = try container()
        try open(container, "collection")
        #expect(container.router.selectedTab == .explore)
        #expect(container.router.explorePath == [.collection])
    }

    @Test("flag off: the deeplink goes Home and says the feature is paused")
    func deeplinkFlagOff() throws {
        let container = try container(collection: false)
        try open(container, "collection")
        #expect(container.router.selectedTab == .home)
        #expect(container.router.explorePath.isEmpty)
        #expect(container.router.isFeaturePausedPresented)
    }

    @Test("logged out, the deeplink asks for login and then opens the page")
    func loginFirst() async throws {
        let auth = FakeAuthRepository()
        auth.loginResult = .success(Fixtures.session())
        let container = try container(loggedIn: false, auth: auth)
        try open(container, "collection")
        #expect(container.router.isLoginPresented)
        #expect(container.router.explorePath.isEmpty)
        try await container.session.login(googleIdToken: "g")
        container.router.loginSucceeded()
        await container.router.pendingNavigation?.value
        #expect(container.router.explorePath == [.collection])
    }

    @Test("the flag turning off while the page is open removes it")
    func flagOffWhileOpen() throws {
        let container = try container()
        try open(container, "collection")
        container.featureFlags.disable(key: "collection")
        #expect(container.router.explorePath.isEmpty)
        #expect(container.router.selectedTab == .home)
        #expect(container.router.isFeaturePausedPresented)
    }

    @Test("a session lost on the page removes it and asks for login")
    func sessionLost() async throws {
        let container = try container()
        try open(container, "collection")
        await container.session.logout()
        #expect(container.router.explorePath.isEmpty)
        #expect(container.router.isLoginPresented)
    }

    @Test("a session lost while the page is not shown does not ask for login")
    func sessionLostElsewhere() async throws {
        let container = try container()
        try open(container, "collection")
        container.router.selectedTab = .me
        await container.session.logout()
        #expect(container.router.explorePath.isEmpty)
        #expect(!container.router.isLoginPresented)
    }

    @Test("close removes the page, a late close does nothing")
    func close() throws {
        let container = try container()
        try open(container, "collection")
        let actions = container.makeCollectionPageActions()
        actions.close()
        #expect(container.router.explorePath.isEmpty)
        container.router.show(.credit, in: .explore)
        actions.close()
        #expect(container.router.explorePath == [.credit])
    }

    @Test("the screen name is recorded only when the page reports it")
    func screenName() throws {
        let container = try container()
        try open(container, "collection")
        #expect(container.router.visibleScreen.screen == .collection)
        #expect(container.router.visibleScreen.isPending)
        let actions = container.makeCollectionPageActions()
        actions.screenViewed("cart")
        #expect(container.router.visibleScreen.isPending)
        actions.screenViewed("collection")
        #expect(!container.router.visibleScreen.isPending)
        actions.close()
        actions.screenViewed("collection")
        try open(container, "collection")
        #expect(container.router.visibleScreen.isPending)
    }

    @Test("the page only reads, so in-app messages may show over it")
    func inAppMessage() throws {
        let container = try container()
        try open(container, "collection")
        #expect(!container.router.blocksInAppMessage)
    }

    @Test("the screen builds the page with the real client and the language")
    func screen() throws {
        let container = try container()
        #expect(container.makeCollectionScreen(make: { _, _, _, _ in emptyPage() }) == nil)
        container.httpClient = try makeBackendClient(FakeTransport())
        var built: [String] = []
        let screen = container.makeCollectionScreen { _, language, theme, _ in
            built.append("\(language) \(theme == .standard ? "default" : "themed")")
            return emptyPage()
        }
        #expect(built.isEmpty)
        _ = try #require(screen).make()
        #expect(built == ["\(L10n.language) default"])
    }
}
