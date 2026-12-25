import Core
import Testing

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
            featureOfRoute: { $0 == Self.route ? .quiz : nil })
    }
}

@Test("existing routes are not behind a flag")
@MainActor func existingRoutesUngated() {
    #expect(Route.details(pokemonId: 1).feature == nil)
    #expect(Route.sessions.feature == nil)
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
