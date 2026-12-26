import AuthDomain
import FavouriteDomain
import Foundation
import Navigation
import TestSupport
import Testing
import Types

@testable import FeatureAuth

struct FakeGoogle: GoogleSignInProviding {
    let result: GoogleIdTokenResult
    func idToken() async -> GoogleIdTokenResult { result }
    func handle(_ url: URL) -> Bool { false }
}

@MainActor
struct LoginViewModelTests {
    let auth = FakeAuthRepository()
    var session: SessionStore { SessionStore(auth: auth, favourites: FavouritesStore(repository: FakeFavouritesRepository())) }

    @Test("success opens the waiting destination")
    func success() async {
        auth.loginResult = .success(Fixtures.session())
        let session = session
        let router = Router(isLoggedIn: { session.isLoggedIn }, isOnboardingCompleted: { true })
        router.show(.details(pokemonId: 25), in: .home)
        let viewModel = LoginViewModel(session: session, google: FakeGoogle(result: .token("g")), router: router)
        await viewModel.signInWithGoogle()
        #expect(!router.isLoginPresented)
        #expect(router.homePath == [.details(pokemonId: 25)])
    }

    @Test("cancel is silent, SDK failure and backend rejection show alerts")
    func failures() async {
        let router = Router(isLoggedIn: { false }, isOnboardingCompleted: { true })
        let cancelled = LoginViewModel(session: session, google: FakeGoogle(result: .cancelled), router: router)
        await cancelled.signInWithGoogle()
        #expect(!cancelled.googleFailed && cancelled.error == nil)

        let failed = LoginViewModel(session: session, google: FakeGoogle(result: .failed), router: router)
        await failed.signInWithGoogle()
        #expect(failed.googleFailed)

        auth.loginResult = .failure(.server(status: 401, code: "invalid_google_token"))
        let rejected = LoginViewModel(session: session, google: FakeGoogle(result: .token("g")), router: router)
        await rejected.signInWithGoogle()
        #expect(rejected.error == .server(status: 401, code: "invalid_google_token"))
        #expect(!rejected.isSigningIn)
    }
}
