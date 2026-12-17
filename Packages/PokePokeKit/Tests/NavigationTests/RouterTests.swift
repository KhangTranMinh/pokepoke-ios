import Foundation
import Testing
@testable import Navigation

final class Flags { var loggedIn = false; var onboarded = true }

func makeRouter(_ flags: Flags) -> Router {
    Router(isLoggedIn: { flags.loggedIn }, isOnboardingCompleted: { flags.onboarded })
}

@Test("route that needs login opens the login sheet, then continues")
func loginGate() {
    let flags = Flags()
    let router = makeRouter(flags)
    router.show(.details(pokemonId: 25), in: .home)
    #expect(router.isLoginPresented)
    #expect(router.homePath.isEmpty)
    flags.loggedIn = true
    router.loginSucceeded()
    #expect(!router.isLoginPresented)
    #expect(router.homePath == [.details(pokemonId: 25)])
}

@Test("dismissing login drops the pending destination")
func loginDismissed() {
    let flags = Flags()
    let router = makeRouter(flags)
    router.open(.init(tab: .me, routes: [.sessions]))
    #expect(router.selectedTab == .me)
    router.loginDismissed()
    flags.loggedIn = true
    router.loginSucceeded()
    #expect(router.mePath.isEmpty)
}

@Test("deeplink before onboarding waits for it")
func deeplinkAfterOnboarding() {
    let flags = Flags()
    flags.onboarded = false
    flags.loggedIn = true
    let router = makeRouter(flags)
    router.open(.init(tab: .favourite))
    #expect(router.selectedTab == .home)
    flags.onboarded = true
    router.onboardingFinished()
    #expect(router.selectedTab == .favourite)
}

@Test("show replaces the path, push appends")
func showAndPush() {
    let flags = Flags()
    flags.loggedIn = true
    let router = makeRouter(flags)
    router.show(.details(pokemonId: 1), in: .home)
    router.push(.details(pokemonId: 2))
    #expect(router.homePath == [.details(pokemonId: 1), .details(pokemonId: 2)])
    router.show(.details(pokemonId: 7), in: .home)
    #expect(router.homePath == [.details(pokemonId: 7)])
}

@Test("deeplink table")
func deeplinks() throws {
    func destination(_ text: String) throws -> Router.Destination? {
        let link = DeepLinkParser.parse(try #require(URL(string: text)), scheme: "pokepoke-dev")
        return link.flatMap(DeepLinkParser.destination(for:))
    }
    #expect(try destination("pokepoke-dev://") == .init(tab: .home))
    #expect(try destination("POKEPOKE-DEV://Favourite/") == .init(tab: .favourite))
    #expect(try destination("pokepoke-dev://me/sessions?x=1") == .init(tab: .me, routes: [.sessions]))
    #expect(try destination("pokepoke-dev://pokemon/25") == .init(tab: .home, routes: [.details(pokemonId: 25)]))
    #expect(try destination("pokepoke-dev://pokemon/0") == nil)
    #expect(try destination("pokepoke-dev://pokemon/abc") == nil)
    #expect(try destination("pokepoke://pokemon/25") == nil)
}

@Test("push of a login-required route while logged out opens the login sheet and keeps the path")
func pushNeedsLogin() {
    let flags = Flags()
    let router = makeRouter(flags)
    router.push(.sessions)
    #expect(router.isLoginPresented)
    #expect(router.mePath.isEmpty && router.homePath.isEmpty)
    flags.loggedIn = true
    router.loginSucceeded()
    #expect(!router.isLoginPresented)
    #expect(router.homePath == [.sessions])        // push dùng tab đang chọn (home)
}
