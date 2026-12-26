import FeatureAuth
import Foundation
import Navigation
import TestSupport
import Testing

@testable import AppShell

/// `LinkOpener.open(url)` cho từng dòng của bảng navigation.md §2, ở các trạng thái đăng nhập / onboarding.
/// Scheme của container test là `pokepoke-dev`.
struct DeepLinkCase: Sendable, CustomTestStringConvertible {
    let url: String
    let tab: AppTab
    /// Path đích của `tab` khi đã đăng nhập.
    let routes: [Route]
    /// Có route cần đăng nhập (chưa đăng nhập → path rỗng + sheet Login).
    let requiresLogin: Bool
    var testDescription: String { url }
}

private nonisolated let validLinks: [DeepLinkCase] = [
    .init(url: "pokepoke-dev://", tab: .home, routes: [], requiresLogin: false),
    .init(url: "pokepoke-dev://home", tab: .home, routes: [], requiresLogin: false),
    .init(url: "pokepoke-dev://favourite", tab: .favourite, routes: [], requiresLogin: false),
    .init(url: "pokepoke-dev://me", tab: .me, routes: [], requiresLogin: false),
    .init(url: "pokepoke-dev://me/sessions", tab: .me, routes: [.sessions], requiresLogin: true),
    .init(url: "pokepoke-dev://pokemon/25", tab: .home, routes: [.details(pokemonId: 25)], requiresLogin: true),
    // không phân biệt hoa thường, bỏ "/" cuối, bỏ query / fragment
    .init(url: "POKEPOKE-DEV://Pokemon/25/", tab: .home, routes: [.details(pokemonId: 25)], requiresLogin: true),
    .init(url: "pokepoke-dev://ME/Sessions/", tab: .me, routes: [.sessions], requiresLogin: true),
    .init(url: "pokepoke-dev://favourite/", tab: .favourite, routes: [], requiresLogin: false),
    .init(url: "pokepoke-dev://home?x=1", tab: .home, routes: [], requiresLogin: false),
    .init(url: "pokepoke-dev://pokemon/7?utm=a&b=c#frag", tab: .home, routes: [.details(pokemonId: 7)], requiresLogin: true),
    .init(url: "pokepoke-dev:///pokemon/25", tab: .home, routes: [.details(pokemonId: 25)], requiresLogin: true),
]

private nonisolated let ignoredLinks = [
    "pokepoke-dev://unknown",
    "pokepoke-dev://pokemon",
    "pokepoke-dev://pokemon/",
    "pokepoke-dev://pokemon/abc",
    "pokepoke-dev://pokemon/0",
    "pokepoke-dev://pokemon/-5",
    "pokepoke-dev://pokemon/25/extra",
    "pokepoke-dev://favourite/extra",
    "pokepoke-dev://me/other",
    "pokepoke-dev://me/sessions/extra",
    "pokepoke://pokemon/25",  // scheme của bản Prod
    "pokepoke-qa://favourite",  // scheme của bản QA
    "https://example.com/pokemon/25",
]

@MainActor private func snapshot(_ router: Router) -> [String] {
    ["\(router.selectedTab)", "\(router.homePath)", "\(router.favouritePath)", "\(router.mePath)", "\(router.isLoginPresented)"]
}

@MainActor private func paths(_ router: Router) -> [AppTab: [Route]] {
    Dictionary(uniqueKeysWithValues: AppTab.allCases.map { ($0, router.path($0)) })
}

@Suite("LinkOpener.open — bảng deeplink")
@MainActor struct LinkOpenerTests {
    @Test("logged in: selects the tab and sets the full path, no login sheet", arguments: validLinks)
    func loggedIn(_ c: DeepLinkCase) throws {
        let container = try makeContainer(onboarded: true, loggedIn: true)
        container.links.open(try #require(URL(string: c.url)))
        #expect(container.router.selectedTab == c.tab)
        #expect(!container.router.isLoginPresented)
        for tab in AppTab.allCases { #expect(container.router.path(tab) == (tab == c.tab ? c.routes : [])) }
    }

    @Test("logged out: login-required rows stop before the route and open the login sheet", arguments: validLinks)
    func loggedOut(_ c: DeepLinkCase) throws {
        let container = try makeContainer(onboarded: true, loggedIn: false)
        container.links.open(try #require(URL(string: c.url)))
        #expect(container.router.selectedTab == c.tab)
        #expect(container.router.isLoginPresented == c.requiresLogin)
        for tab in AppTab.allCases {
            #expect(container.router.path(tab) == (tab == c.tab && !c.requiresLogin ? c.routes : []))
        }
    }

    @Test("logged out: closing the login sheet drops the pending destination", arguments: validLinks.filter(\.requiresLogin))
    func loggedOutThenDismissed(_ c: DeepLinkCase) throws {
        let container = try makeContainer(onboarded: true, loggedIn: false)
        container.links.open(try #require(URL(string: c.url)))
        container.router.loginDismissed()
        #expect(!container.router.isLoginPresented)
        #expect(container.router.path(c.tab).isEmpty)
        container.router.loginSucceeded()
        #expect(container.router.path(c.tab).isEmpty)  // không còn đích chờ
    }

    @Test("logged out: signing in after the login sheet opens the pending destination", arguments: validLinks.filter(\.requiresLogin))
    func loggedOutThenSignedIn(_ c: DeepLinkCase) async throws {
        let auth = FakeAuthRepository()
        auth.loginResult = .success(Fixtures.session())
        let container = try makeContainer(onboarded: true, loggedIn: false, auth: auth)
        container.links.open(try #require(URL(string: c.url)))
        try await container.session.login(googleIdToken: "token")  // như LoginViewModel: lưu phiên rồi báo router
        container.router.loginSucceeded()
        #expect(!container.router.isLoginPresented)
        #expect(container.router.selectedTab == c.tab)
        #expect(container.router.path(c.tab) == c.routes)
    }

    @Test("onboarding not completed: nothing happens until onboarding finishes, then the table applies", arguments: validLinks)
    func beforeOnboarding(_ c: DeepLinkCase) throws {
        let container = try makeContainer(onboarded: false, loggedIn: true)
        let before = snapshot(container.router)
        container.links.open(try #require(URL(string: c.url)))
        #expect(snapshot(container.router) == before)
        container.makeOnboardingViewModel().finish()
        #expect(container.router.selectedTab == c.tab)
        #expect(container.router.path(c.tab) == c.routes)
        #expect(!container.router.isLoginPresented)
    }

    @Test(
        "onboarding not completed and logged out: login-required rows open the login sheet after onboarding",
        arguments: validLinks.filter(\.requiresLogin))
    func beforeOnboardingLoggedOut(_ c: DeepLinkCase) async throws {
        let auth = FakeAuthRepository()
        auth.loginResult = .success(Fixtures.session())
        let container = try makeContainer(onboarded: false, loggedIn: false, auth: auth)
        container.links.open(try #require(URL(string: c.url)))
        #expect(!container.router.isLoginPresented)
        container.makeOnboardingViewModel().finish()
        #expect(container.router.isLoginPresented)
        #expect(container.router.selectedTab == c.tab)
        #expect(container.router.path(c.tab).isEmpty)
        try await container.session.login(googleIdToken: "token")
        container.router.loginSucceeded()
        #expect(container.router.path(c.tab) == c.routes)
    }

    @Test("unknown / invalid / foreign-scheme URLs keep the current screen", arguments: ignoredLinks, [true, false])
    func ignored(_ url: String, loggedIn: Bool) throws {
        let container = try makeContainer(onboarded: true, loggedIn: loggedIn)
        container.router.selectedTab = .favourite
        let before = paths(container.router)
        container.links.open(try #require(URL(string: url)))
        #expect(container.router.selectedTab == .favourite)
        #expect(paths(container.router) == before)
        #expect(!container.router.isLoginPresented)
    }

    @Test("ignored URL before onboarding leaves nothing pending", arguments: ignoredLinks)
    func ignoredBeforeOnboarding(_ url: String) throws {
        let container = try makeContainer(onboarded: false, loggedIn: true)
        container.links.open(try #require(URL(string: url)))
        container.makeOnboardingViewModel().finish()
        #expect(container.router.selectedTab == .home)
        #expect(paths(container.router).values.allSatisfy { $0.isEmpty })
        #expect(!container.router.isLoginPresented)
    }

    @Test("a later deeplink replaces the whole path of the target tab")
    func replacesPath() throws {
        let container = try makeContainer(onboarded: true, loggedIn: true)
        container.links.open(try #require(URL(string: "pokepoke-dev://pokemon/25")))
        container.links.open(try #require(URL(string: "pokepoke-dev://pokemon/4")))
        #expect(container.router.homePath == [.details(pokemonId: 4)])
        container.links.open(try #require(URL(string: "pokepoke-dev://home")))
        #expect(container.router.homePath.isEmpty)
    }
}

@Test("cold-start deeplink to a Pokémon: onboarding, then login, then details")
@MainActor func coldStart() throws {
    let container = try makeContainer(onboarded: false, loggedIn: false)
    container.links.open(try #require(URL(string: "pokepoke-dev://pokemon/25")))
    #expect(!container.router.isLoginPresented)  // chờ onboarding
    container.makeOnboardingViewModel().finish()
    #expect(container.router.isLoginPresented)
    #expect(container.router.homePath.isEmpty)
}

@Test("notification payload opens details when logged in, wrong type is ignored")
@MainActor func notification() throws {
    let container = try makeContainer(onboarded: true, loggedIn: true)
    container.links.openNotification(["type": "other", "pokemonId": "25"])
    #expect(container.router.homePath.isEmpty)
    container.links.openNotification(["type": "random_pokemon", "pokemonId": "25"])
    #expect(container.router.homePath == [.details(pokemonId: 25)])
}

/// Google nhận mọi URL: chứng minh `open` hỏi Google trước, rồi mới tới deeplink.
struct HandlesEverything: GoogleSignInProviding {
    func idToken() async -> GoogleIdTokenResult { .failed }
    func handle(_ url: URL) -> Bool { true }
}

@Test("a URL handled by Google sign-in does not navigate")
@MainActor func googleCallbackIsNotADeeplink() throws {
    let container = try makeContainer(onboarded: true, loggedIn: true, google: HandlesEverything())
    container.links.open(try #require(URL(string: "pokepoke-dev://pokemon/25")))
    #expect(container.router.homePath.isEmpty)
    #expect(container.router.selectedTab == .home)
    #expect(!container.router.isLoginPresented)
}

@Test("a URL not handled by Google navigates through the deeplink table")
@MainActor func deeplinkNavigates() throws {
    let container = try makeContainer(onboarded: true, loggedIn: true)
    container.links.open(try #require(URL(string: "pokepoke-dev://pokemon/25")))
    #expect(container.router.homePath == [.details(pokemonId: 25)])
}
