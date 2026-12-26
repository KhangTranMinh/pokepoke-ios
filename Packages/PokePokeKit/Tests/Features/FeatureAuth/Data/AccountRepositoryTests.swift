import Foundation
import TestSupport
import Testing
import Types

@testable import AuthData

struct AccountRepositoryTests {
    let transport = FakeTransport()

    @Test("login writes the session to the secure store")
    func login() async throws {
        transport.on(
            "POST v1/auth/google",
            .json(
                status: 200,
                body: """
                    {"status":"authenticated","session":{"accessToken":"acc","accessTokenExpiresAt":"2027-01-01T00:15:00Z",
                     "refreshToken":"ref","refreshTokenExpiresAt":"2027-01-31T00:00:00Z"},
                     "user":{"id":"u1","email":"ash@example.com","displayName":"Ash"}}
                    """))
        let secure = InMemorySecureStore()
        let tokens = TokenStore(secure: secure)
        let repository = AuthRepositoryImpl(
            client: try makeBackendClient(transport), secure: secure, tokens: tokens,
            now: { Date(timeIntervalSince1970: 100) })
        let session = try await repository.login(googleIdToken: "g")
        #expect(session.userId == "u1")
        #expect(tokens.current == "acc")
        #expect(tokens.refreshToken == "ref")
        #expect(try secure.string("access_token") == "acc")
        #expect(try secure.string("access_token_expires_at") != nil)
        #expect(try secure.string("refresh_token") == "ref")
        #expect(try secure.string("refresh_token_expires_at") != nil)
        #expect(repository.storedSession() == session)
        #expect(transport.requests.first?.value(forHTTPHeaderField: "Authorization") == nil)

        await repository.clearLocal()
        #expect(repository.storedSession() == nil)
        #expect(tokens.current == nil)
    }

    @Test("rejected Google token surfaces the server code")
    func rejected() async throws {
        transport.on("POST v1/auth/google", .json(status: 401, body: #"{"error":{"code":"invalid_google_token"}}"#))
        let secure = InMemorySecureStore()
        let repository = AuthRepositoryImpl(client: try makeBackendClient(transport), secure: secure, tokens: TokenStore(secure: secure))
        await #expect(throws: AppError.server(status: 401, code: "invalid_google_token")) {
            try await repository.login(googleIdToken: "g")
        }
    }

    @Test("refreshAccount with a different user id is notFound and keeps the stored session")
    func refreshAccountOtherUser() async throws {
        transport.on(
            "POST v1/auth/google",
            .json(
                status: 200,
                body: """
                    {"status":"authenticated","session":{"accessToken":"acc","accessTokenExpiresAt":"2027-01-01T00:15:00Z",
                     "refreshToken":"ref","refreshTokenExpiresAt":"2027-01-31T00:00:00Z"},
                     "user":{"id":"u1","email":"ash@example.com","displayName":"Ash"}}
                    """))
        let secure = InMemorySecureStore()
        // `now` cố định: Date.now đi qua chuỗi timeIntervalSince1970 có thể lệch 1 ulp → so sánh == chập chờn.
        let repository = AuthRepositoryImpl(
            client: try makeBackendClient(transport), secure: secure, tokens: TokenStore(secure: secure),
            now: { Date(timeIntervalSince1970: 1_700_000_000) })
        let session = try await repository.login(googleIdToken: "g")

        transport.on("GET v1/me", .json(status: 200, body: #"{"id":"u2","email":"b@example.com","displayName":"Misty"}"#))
        await #expect(throws: AppError.notFound) { try await repository.refreshAccount() }
        #expect(repository.storedSession() == session)

        transport.on("GET v1/me", .json(status: 200, body: #"{"id":"u1","email":"new@example.com","displayName":"Ash K"}"#))
        let fresh = try await repository.refreshAccount()
        #expect(fresh.email == "new@example.com")
        #expect(fresh.loggedInAt == session.loggedInAt)
    }
}
