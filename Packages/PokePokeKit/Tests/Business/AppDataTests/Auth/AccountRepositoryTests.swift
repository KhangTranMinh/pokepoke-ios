import Domain
import Foundation
import TestSupport
import Testing
import Types

@testable import AppData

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
            client: try makeClient(transport), secure: secure, tokens: tokens,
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
        let repository = AuthRepositoryImpl(client: try makeClient(transport), secure: secure, tokens: TokenStore(secure: secure))
        await #expect(throws: AppError.server(status: 401, code: "invalid_google_token")) {
            try await repository.login(googleIdToken: "g")
        }
    }

    @Test("favourites fetch replaces the cache")
    func favourites() async throws {
        let database = try AppDatabase.makeContainer(inMemory: true)
        let repository = FavouritesRepositoryImpl(client: try makeClient(transport), container: database)
        transport.on(
            "GET v1/me/favourites",
            .json(
                status: 200,
                body: """
                    {"items":[{"pokemon":{"id":25,"name":"pikachu","imageUrl":"https://x/a.png","thumbnailUrl":"https://x/t.png"},
                               "addedAt":"2026-12-15T10:00:00Z"}]}
                    """))
        #expect(try await repository.fetch().map(\.pokemon.id) == [25])
        #expect(try await repository.cached().map(\.pokemon.id) == [25])
        await repository.clearCache()
        #expect(try await repository.cached().isEmpty)
    }
}
