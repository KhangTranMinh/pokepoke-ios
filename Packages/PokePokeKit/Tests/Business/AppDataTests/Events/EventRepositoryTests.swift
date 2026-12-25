import AppCommon
import AppState
import Core
import Domain
import Foundation
import Networking
import SwiftData
import TestSupport
import Testing

@testable import AppData

private func makeEventClient(
    _ transport: FakeTransport, unauthorized: CallRecorder<String> = CallRecorder(), refreshes: CallCounter = CallCounter(),
    session: UsageSessionID = UsageSessionID()
) throws -> HTTPClient {
    HTTPClient(
        baseURL: try #require(URL(string: "https://example.com/")), transport: transport,
        headers: {
            ClientHeaders.make(
                language: "en", deviceName: "iPhone", appVersion: "1.0.0", installationId: "install-1",
                sessionId: session.current)
        },
        token: { "abc" }, onUnauthorized: { unauthorized.record($0) },
        refresh: { _ in
            refreshes.increment()
            return .loggedOut
        }, errorRules: .backend())
}

private func event(
    _ id: String, name: UsageEventName = .screenViewed, seq: Int = 2, screen: AppScreen? = .home, topic: String? = nil
) -> UsageEvent {
    UsageEvent(
        id: id, name: name, sessionId: "c1a5f0c2-6a52-4c39-9a7a-4f1d2b8e7f33", seq: seq,
        occurredAt: Date(timeIntervalSince1970: 1_798_444_800.125), userId: "u1", screen: screen, topic: topic)
}

private func makeEventRepository(
    _ client: HTTPClient, store: InMemoryKeyValueStore = InMemoryKeyValueStore(), container: ModelContainer? = nil
) throws -> EventRepositoryImpl {
    EventRepositoryImpl(client: client, store: store, container: try container ?? AppDatabase.makeContainer(inMemory: true))
}

@Suite("Event repository (api.md §15)")
struct EventRepositoryTests {
    @Test("the body matches api.md and never carries the user id")
    func body() async throws {
        let transport = FakeTransport()
        transport.on("POST v1/events", .json(status: 200, body: #"{ "accepted": 2, "duplicates": 0, "rejected": [] }"#))
        let repository = try makeEventRepository(makeEventClient(transport))
        try await repository.send(
            [event("a", name: .appOpened, seq: 1, screen: nil), event("b")], authorized: true)
        let request = try #require(transport.requests.first)
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer abc")
        #expect(request.value(forHTTPHeaderField: "X-Installation-Id") == "install-1")
        let data = try #require(request.httpBody)
        let json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let events = try #require(json["events"] as? [[String: Any]])
        #expect(Set(events[0].keys) == ["id", "name", "sessionId", "seq", "occurredAt", "properties"])
        #expect(events[0]["name"] as? String == "app_opened")
        #expect((events[0]["properties"] as? [String: Any])?.isEmpty == true)
        #expect(events[1]["properties"] as? [String: String] == ["screen": "home"])
        #expect(events[1]["seq"] as? Int == 2)
        #expect(events[1]["occurredAt"] as? String == "2026-12-28T08:00:00.125Z")
    }

    @Test("a send without Bearer has no token and a 401 neither refreshes nor signs out")
    func anonymous() async throws {
        let transport = FakeTransport()
        transport.on("POST v1/events", .json(status: 401, body: #"{"error":{"code":"token_expired"}}"#))
        let unauthorized = CallRecorder<String>()
        let refreshes = CallCounter()
        let repository = try makeEventRepository(makeEventClient(transport, unauthorized: unauthorized, refreshes: refreshes))
        await #expect(throws: AppError.server(status: 401, code: "token_expired")) {
            try await repository.send([event("a")], authorized: false)
        }
        #expect(transport.requests.count == 1)
        #expect(transport.requests[0].value(forHTTPHeaderField: "Authorization") == nil)
        #expect(refreshes.value == 0)
        #expect(unauthorized.values.isEmpty)
    }

    @Test("Google login carries the installation and usage session ids")
    func loginHeaders() async throws {
        let transport = FakeTransport()
        let session = UsageSessionID()
        session.set("c1a5f0c2-6a52-4c39-9a7a-4f1d2b8e7f33")
        let secure = InMemorySecureStore()
        let auth = AuthRepositoryImpl(
            client: try makeEventClient(transport, session: session), secure: secure, tokens: TokenStore(secure: secure))
        _ = try? await auth.login(googleIdToken: "google")
        let request = try #require(transport.requests.first)
        #expect(request.url?.path == "/v1/auth/google")
        #expect(request.value(forHTTPHeaderField: "X-Installation-Id") == "install-1")
        #expect(request.value(forHTTPHeaderField: "X-Session-Id") == "c1a5f0c2-6a52-4c39-9a7a-4f1d2b8e7f33")
        #expect(request.value(forHTTPHeaderField: "Authorization") == nil)
    }

    @Test("a batch holds at most 30 events and 16 KB")
    func batch() throws {
        let repository = try makeEventRepository(makeEventClient(FakeTransport()))
        #expect(repository.batch(from: (1...40).map { event("e\($0)") }).count == 30)
        let large = (1...30).map { event("e\($0)", topic: String(repeating: "t", count: 1000)) }
        let batch = repository.batch(from: large)
        #expect(batch.count < 30 && !batch.isEmpty)
        #expect(try EventRepositoryImpl.body(batch).count <= 16 * 1024)
        #expect(batch.map(\.id) == large.prefix(batch.count).map(\.id))
    }

    @Test("the queue keeps order across instances, drops the oldest when full, deletes and clears")
    func queue() async throws {
        let container = try AppDatabase.makeContainer(inMemory: true)
        let client = try makeEventClient(FakeTransport())
        let repository = try makeEventRepository(client, container: container)
        for id in ["a", "b", "c", "d"] { await repository.add(event(id), capacity: 3) }
        let reopened = try makeEventRepository(client, container: container)
        #expect(await reopened.pending().map(\.id) == ["b", "c", "d"])
        #expect(await reopened.pending().first == event("b"))
        #expect(await reopened.delete(ids: ["b", "d"]))
        #expect(await reopened.pending().map(\.id) == ["c"])
        await reopened.clear()
        #expect(await reopened.pending().isEmpty)
    }

    @Test("adding the event table keeps the data of the existing store")
    func upgrade() throws {
        let url = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).store")
        defer { try? FileManager.default.removeItem(at: url) }
        do {
            let old = Schema([CachedPokemon.self, CachedFavourite.self, CacheValue.self])
            let container = try ModelContainer(for: old, configurations: ModelConfiguration(schema: old, url: url))
            let context = ModelContext(container)
            context.insert(CacheValue(key: "total", number: 60))
            try context.save()
        }
        let new = AppDatabase.schema
        let container = try ModelContainer(for: new, configurations: ModelConfiguration(schema: new, url: url))
        let context = ModelContext(container)
        #expect(try context.fetch(FetchDescriptor<CacheValue>()).map(\.number) == [60])
        #expect(try context.fetchCount(FetchDescriptor<CachedEvent>()) == 0)
    }

    @Test("sharing is on by default and the choice is stored")
    func sharing() throws {
        let store = InMemoryKeyValueStore()
        let repository = try makeEventRepository(makeEventClient(FakeTransport()), store: store)
        #expect(!repository.isSharingDisabled())
        repository.setSharingDisabled(true)
        #expect(try makeEventRepository(makeEventClient(FakeTransport()), store: store).isSharingDisabled())
    }
}
