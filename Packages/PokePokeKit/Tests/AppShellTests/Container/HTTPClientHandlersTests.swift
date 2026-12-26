import Networking
import TestSupport
import Testing

@testable import AppShell

@Suite("HTTPClient handlers")
@MainActor struct HTTPClientHandlersTests {
    @Test("before anything is connected a refresh means logged out")
    func unconnected() async {
        #expect(await HTTPClientHandlers().refresh("t") == .loggedOut)
    }

    @Test("a rejected token ends the session, a stale one does not")
    func unauthorized() async throws {
        let container = try makeContainer(
            onboarded: true, loggedIn: true, auth: FakeAuthRepository(session: Fixtures.session(), token: "t"))
        let handlers = HTTPClientHandlers()
        await handlers.unauthorized("t")
        #expect(container.session.isLoggedIn)
        handlers.connect(to: container)
        await handlers.unauthorized("stale")
        #expect(container.session.isLoggedIn)
        await handlers.unauthorized("t")
        #expect(!container.session.isLoggedIn)
    }
}
