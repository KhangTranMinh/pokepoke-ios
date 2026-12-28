import Foundation
import Testing
import Types

@testable import Navigation

/// Chưa có route nào sau cờ: giả lập Details #999 nằm sau cờ quiz.
@MainActor private final class Gated {
    var loggedIn = true
    var enabled = false
    var onWait: () -> Void = {}
    static let route = Route.details(pokemonId: 999)

    func router() -> Router {
        Router(
            isLoggedIn: { self.loggedIn }, isOnboardingCompleted: { true },
            isFeatureEnabled: { _ in self.enabled }, waitForFeatures: { self.onWait() },
            featuresOfRoute: { $0 == Self.route ? [.quiz] : [] })
    }
}

@Test("existing routes are not behind a flag")
@MainActor func existingRoutesUngated() {
    #expect(Route.details(pokemonId: 1).features.isEmpty)
    #expect(Route.sessions.features.isEmpty)
}

@Test("opening a route whose flag is off goes Home and reports it")
@MainActor func pausedRoute() {
    let gated = Gated()
    let router = gated.router()
    router.show(.details(pokemonId: 1), in: .home)
    router.open(.init(tab: .me, routes: [Gated.route]))
    #expect(router.selectedTab == .home)
    #expect(router.homePath.isEmpty)
    #expect(router.mePath.isEmpty)
    #expect(router.isFeaturePausedPresented)
}

@Test("opening a route whose flag is on works")
@MainActor func enabledRoute() {
    let gated = Gated()
    gated.enabled = true
    let router = gated.router()
    router.show(Gated.route, in: .favourite)
    #expect(router.favouritePath == [Gated.route])
    #expect(!router.isFeaturePausedPresented)
}

@Test("flag turned off while on the screen leaves it")
@MainActor func turnedOffWhileShown() {
    let gated = Gated()
    gated.enabled = true
    let router = gated.router()
    router.show(Gated.route, in: .me)
    gated.enabled = false
    router.featuresChanged()
    #expect(router.selectedTab == .home)
    #expect(router.mePath.isEmpty)
    #expect(router.isFeaturePausedPresented)
}

@Test("a paused screen in another tab is removed quietly")
@MainActor func otherTab() {
    let gated = Gated()
    gated.enabled = true
    let router = gated.router()
    router.show(Gated.route, in: .me)
    router.selectedTab = .favourite
    gated.enabled = false
    router.featuresChanged()
    #expect(router.selectedTab == .favourite)
    #expect(router.mePath.isEmpty)
    #expect(!router.isFeaturePausedPresented)
}

@Test("after login the router waits for the flags before deciding", arguments: [true, false])
@MainActor func waitsAfterLogin(enabledForUser: Bool) async {
    let gated = Gated()
    gated.loggedIn = false
    let router = gated.router()
    router.show(Gated.route, in: .home)
    #expect(router.isLoginPresented)
    #expect(!router.isFeaturePausedPresented)
    gated.loggedIn = true
    gated.onWait = { gated.enabled = enabledForUser }
    router.loginSucceeded()
    await router.pendingNavigation?.value
    #expect(!router.isFeaturePausedPresented)  // sheet Login chưa đóng xong
    router.loginDismissed()  // `onDismiss` của sheet
    #expect(router.homePath == (enabledForUser ? [Gated.route] : []))
    #expect(router.isFeaturePausedPresented == !enabledForUser)
}

@Test("going somewhere else while waiting drops the pending destination")
@MainActor func navigatedAway() async {
    let gated = Gated()
    gated.loggedIn = false
    gated.enabled = true
    let router = gated.router()
    router.show(Gated.route, in: .home)
    gated.loggedIn = true
    router.loginSucceeded()
    router.open(.init(tab: .favourite))
    await router.pendingNavigation?.value
    #expect(router.selectedTab == .favourite)
    #expect(router.homePath.isEmpty)
}

@Test("credit history is behind credit_balance and needs login")
@MainActor func creditRoute() {
    #expect(Route.credit.features == [.creditBalance, .topup])
    #expect(Route.credit.requiresLogin)
}

@Test("me/credit waits for login and the flags; the paused alert waits for the sheet", arguments: [true, false])
@MainActor func creditDeeplink(enabledForUser: Bool) async throws {
    let gated = Gated()
    gated.loggedIn = false
    let router = Router(
        isLoggedIn: { gated.loggedIn }, isOnboardingCompleted: { true },
        isFeatureEnabled: { $0 == .creditBalance && gated.enabled }, waitForFeatures: { gated.enabled = enabledForUser })
    let url = try #require(URL(string: "pokepoke-dev://me/credit"))
    let link = try #require(DeepLinkParser.parse(url, scheme: "pokepoke-dev"))
    router.open(try #require(DeepLinkParser.destination(for: link)))
    #expect(router.isLoginPresented)
    #expect(router.mePath.isEmpty)

    gated.loggedIn = true
    router.loginSucceeded()
    await router.pendingNavigation?.value
    #expect(!router.isFeaturePausedPresented)
    router.loginDismissed()

    #expect(router.selectedTab == (enabledForUser ? .me : .home))
    #expect(router.mePath == (enabledForUser ? [.credit] : []))
    #expect(router.isFeaturePausedPresented == !enabledForUser)
}

@Test("signing out removes credit history from every tab")
@MainActor func signedOutRemovesCredit() {
    let gated = Gated()
    let router = Router(isLoggedIn: { true }, isOnboardingCompleted: { true }, isFeatureEnabled: { _ in gated.enabled })
    gated.enabled = true
    router.show(.credit, in: .me)
    router.show(.creditHistory, in: .me)
    router.selectedTab = .favourite
    router.signedOut()
    #expect(router.mePath.isEmpty)
}

@Test("the Credit page opens with either flag; subscription and transaction history need login")
@MainActor func creditRoutes() throws {
    #expect(Route.credit.features == [.creditBalance, .topup])
    #expect(Route.subscription.features == [.subscription])
    #expect(Route.transactions.features.isEmpty)
    #expect(Route.creditHistory.features == [.creditBalance] && Route.creditHistory.requiresLogin)
    #expect(Route.credit.requiresLogin && Route.transactions.requiresLogin)
}

@Test(
    "the Credit page is paused only when both flags are off",
    arguments: [(true, true), (true, false), (false, true), (false, false)])
@MainActor func creditFlags(balance: Bool, topUp: Bool) {
    let router = Router(
        isLoggedIn: { true }, isOnboardingCompleted: { true },
        isFeatureEnabled: { ($0 == .creditBalance && balance) || ($0 == .topup && topUp) })
    router.selectedTab = .me
    router.push(.credit)
    #expect(router.mePath == (balance || topUp ? [.credit] : []))
    #expect(router.isFeaturePausedPresented == !(balance || topUp))
}

@Test(
    "me/credit and me/subscription open their screens; store links are unknown",
    arguments: [("me/credit", Route.credit), ("me/subscription", .subscription), ("store", nil), ("store/subscription", nil)])
@MainActor func paymentLinks(path: String, route: Route?) throws {
    let url = try #require(URL(string: "pokepoke-dev://\(path)"))
    let link = try #require(DeepLinkParser.parse(url, scheme: "pokepoke-dev"))
    #expect(DeepLinkParser.destination(for: link) == route.map { .init(tab: .me, routes: [$0]) })
}
