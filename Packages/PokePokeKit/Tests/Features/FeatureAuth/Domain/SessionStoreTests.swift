import AuthDomain
import FavouriteDomain
import TestSupport
import Testing
import Types

@MainActor
struct SessionStoreTests {
    @Test("login stores the session and syncs favourites")
    func login() async throws {
        let auth = FakeAuthRepository()
        auth.loginResult = .success(Fixtures.session())
        let favouritesRepo = FakeFavouritesRepository()
        let store = SessionStore(auth: auth, favourites: FavouritesStore(repository: favouritesRepo))
        try await store.login(googleIdToken: "g")
        #expect(store.isLoggedIn)
        for _ in 0..<20 where favouritesRepo.fetchCount == 0 { await Task.yield() }
        #expect(favouritesRepo.fetchCount == 1)
    }

    @Test("rejected Google token throws and stays logged out")
    func loginRejected() async {
        let auth = FakeAuthRepository()
        auth.loginResult = .failure(.server(status: 401, code: "invalid_google_token"))
        let store = SessionStore(auth: auth, favourites: FavouritesStore(repository: FakeFavouritesRepository()))
        await #expect(throws: AppError.server(status: 401, code: "invalid_google_token")) {
            try await store.login(googleIdToken: "g")
        }
        #expect(!store.isLoggedIn)
    }

    @Test("401 for the current token signs out once, stale token is ignored")
    func unauthorized() async {
        let auth = FakeAuthRepository(session: Fixtures.session(), token: "t1")
        let favouritesRepo = FakeFavouritesRepository()
        let store = SessionStore(auth: auth, favourites: FavouritesStore(repository: favouritesRepo))
        await store.handleUnauthorized(token: "old")
        #expect(store.isLoggedIn)
        await store.handleUnauthorized(token: "t1")
        await store.handleUnauthorized(token: "t1")
        #expect(!store.isLoggedIn)
        #expect(auth.clearCount == 1)
        #expect(favouritesRepo.clearCount == 1)
    }

    @Test("logout tells the server then clears local data")
    func logout() async {
        let auth = FakeAuthRepository(session: Fixtures.session(), token: "t1")
        let store = SessionStore(auth: auth, favourites: FavouritesStore(repository: FakeFavouritesRepository()))
        await store.logout()
        #expect(!store.isLoggedIn)
        #expect(auth.logoutCount == 1)
    }

    @Test("start while logged out does not call any repository")
    func startLoggedOut() async {
        let auth = FakeAuthRepository()
        let favouritesRepo = FakeFavouritesRepository()
        let store = SessionStore(auth: auth, favourites: FavouritesStore(repository: favouritesRepo))
        await store.start()
        #expect(!store.isLoggedIn)
        #expect(favouritesRepo.fetchCount == 0)
        #expect(auth.logoutCount == 0 && auth.clearCount == 0)
    }
}
