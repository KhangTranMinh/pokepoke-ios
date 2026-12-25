import Domain
import Foundation
import Networking
import TestSupport
import Testing
import Types

@testable import AppData

private let loginJSON = """
    {"status":"authenticated","session":{"accessToken":"acc1","accessTokenExpiresAt":"2027-01-01T00:15:00Z",
     "refreshToken":"ref1","refreshTokenExpiresAt":"2027-01-31T00:00:00Z"},
     "user":{"id":"u1","email":"ash@example.com","displayName":"Ash"}}
    """
private let refreshJSON = """
    {"session":{"accessToken":"acc2","accessTokenExpiresAt":"2027-01-01T00:30:00Z",
     "refreshToken":"ref2","refreshTokenExpiresAt":"2027-01-31T00:15:00Z"}}
    """

struct TokenRefreshTests {
    let transport = FakeTransport()
    let secure = InMemorySecureStore()
    let tokens: TokenStore
    let repository: AuthRepositoryImpl

    init() throws {
        tokens = TokenStore(secure: secure)
        repository = AuthRepositoryImpl(
            client: try makeClient(transport), secure: secure, tokens: tokens,
            now: { Date(timeIntervalSince1970: 100) })
    }

    private func login() async throws {
        transport.on("POST v1/auth/google", .json(status: 200, body: loginJSON))
        _ = try await repository.login(googleIdToken: "g")
    }

    private func refreshRequests() -> [URLRequest] { transport.requests.filter { $0.url?.path.hasSuffix("v1/auth/refresh") == true } }

    @Test("storedSession without refresh_token is nil and TokenStore stays empty")
    func missingRefreshToken() async throws {
        try await login()
        try secure.set(nil, "refresh_token")
        #expect(repository.storedSession() == nil)
        #expect(TokenStore(secure: secure).current == nil)
    }

    @Test("TokenStore loads the pair from the Keychain")
    func tokenStoreLoads() async throws {
        try await login()
        let reloaded = TokenStore(secure: secure)
        #expect(reloaded.current == "acc1")
        #expect(reloaded.refreshToken == "ref1")
    }

    @Test("refresh sends only the refresh token without Authorization and overwrites both tokens")
    func refreshSuccess() async throws {
        try await login()
        transport.on("POST v1/auth/refresh", .json(status: 200, body: refreshJSON))
        let result = await repository.refreshTokens(expired: "acc1")
        #expect(result == .refreshed(accessToken: "acc2"))
        let sent = try #require(refreshRequests().first)
        #expect(sent.value(forHTTPHeaderField: "Authorization") == nil)
        #expect(String(decoding: try #require(sent.httpBody), as: UTF8.self) == #"{"refreshToken":"ref1"}"#)
        #expect(tokens.current == "acc2")
        #expect(tokens.refreshToken == "ref2")
        #expect(try secure.string("access_token") == "acc2")
        #expect(try secure.string("refresh_token") == "ref2")
        #expect(try secure.string("refresh_token_expires_at") != nil)
    }

    @Test("two overlapping refreshes send exactly one request and share the result")
    func singleFlight() async throws {
        try await login()
        transport.on("POST v1/auth/refresh", .json(status: 200, body: refreshJSON))
        let gate = Gate()
        transport.hold("POST v1/auth/refresh", until: gate)
        let first = Task { await repository.refreshTokens(expired: "acc1") }
        while refreshRequests().isEmpty { await Task.yield() }
        let second = Task { await repository.refreshTokens(expired: "acc1") }
        for _ in 0..<50 { await Task.yield() }
        await gate.open()
        let results = await [first.value, second.value]
        #expect(results == [.refreshed(accessToken: "acc2"), .refreshed(accessToken: "acc2")])
        #expect(refreshRequests().count == 1)
    }

    @Test("expired token different from the current one returns the current without a network call")
    func alreadyRefreshed() async throws {
        try await login()
        let result = await repository.refreshTokens(expired: "older")
        #expect(result == .refreshed(accessToken: "acc1"))
        #expect(refreshRequests().isEmpty)
    }

    @Test("no refresh token means loggedOut without a network call")
    func noRefreshToken() async {
        #expect(await repository.refreshTokens(expired: "x") == .loggedOut)
        #expect(transport.requests.isEmpty)
    }

    @Test("refresh 401 is loggedOut")
    func refreshUnauthorized() async throws {
        try await login()
        transport.on(
            "POST v1/auth/refresh",
            .json(status: 401, body: #"{"error":{"code":"unauthorized","message":"Invalid or expired refresh token"}}"#))
        #expect(await repository.refreshTokens(expired: "acc1") == .loggedOut)
    }

    @Test("refresh network error is failed and keeps the old tokens")
    func refreshOffline() async throws {
        try await login()
        transport.on("POST v1/auth/refresh", .failure(.notConnectedToInternet))
        #expect(await repository.refreshTokens(expired: "acc1") == .failed(.noConnection))
        #expect(tokens.current == "acc1")
        #expect(tokens.refreshToken == "ref1")
        #expect(try secure.string("refresh_token") == "ref1")
    }

    @Test("logout sends the refresh token in the body without Authorization")
    func logoutBody() async throws {
        try await login()
        transport.on("POST v1/auth/logout", .json(status: 204, body: ""))
        try await repository.logout()
        let sent = try #require(transport.requests.last)
        #expect(sent.url?.path.hasSuffix("v1/auth/logout") == true)
        #expect(sent.value(forHTTPHeaderField: "Authorization") == nil)
        #expect(String(decoding: try #require(sent.httpBody), as: UTF8.self) == #"{"refreshToken":"ref1"}"#)
    }

    @Test("logout without a refresh token skips the request")
    func logoutWithoutToken() async throws {
        try await repository.logout()
        #expect(transport.requests.isEmpty)
    }
}
