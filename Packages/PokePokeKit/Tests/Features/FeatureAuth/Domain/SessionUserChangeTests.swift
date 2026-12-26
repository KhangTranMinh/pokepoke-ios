import AuthDomain
import FavouriteDomain
import TestSupport
import Testing
import Types

@Test("login, logout and 401 report that the user changed")
@MainActor func userChangeCallback() async throws {
    let auth = FakeAuthRepository()
    auth.loginResult = .success(Fixtures.session())
    let store = SessionStore(auth: auth, favourites: FavouritesStore(repository: FakeFavouritesRepository()))
    var states: [Bool] = []
    store.onUserChange = { states.append(store.isLoggedIn) }
    try await store.login(googleIdToken: "g")
    await store.logout()
    try await store.login(googleIdToken: "h")
    await store.handleUnauthorized(token: "token-h")
    #expect(states == [true, false, true, false])
}
