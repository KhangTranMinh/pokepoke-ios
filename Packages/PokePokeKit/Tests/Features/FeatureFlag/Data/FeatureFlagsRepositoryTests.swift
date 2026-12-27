import FlagDomain
import Foundation
import Networking
import TestSupport
import Testing
import Types

@testable import FlagData
@testable import HeartbeatData

/// Mẫu ở api.md §13.1.
private let sample = """
    { "features": { "credit_balance": true, "event_tracking": true, "quiz": false,
      "chatbot": false, "rewards": false, "collection": false, "topup": false, "subscription": false,
      "appearance": false, "inapp_message": false } }
    """

private func makeRepository(_ transport: FakeTransport, store: InMemoryKeyValueStore) throws -> FeatureFlagsRepositoryImpl {
    let client = HTTPClient(
        baseURL: try #require(URL(string: "https://example.com/")), transport: transport, headers: { [:] },
        token: { "abc" }, onUnauthorized: { _ in }, errorRules: serverErrorRules())
    return FeatureFlagsRepositoryImpl(client: client, store: store)
}

@Test("GET v1/features decodes every declared key and sends the token")
func fetchFeatures() async throws {
    let transport = FakeTransport()
    transport.on("GET v1/features", .json(status: 200, body: sample))
    let repository = try makeRepository(transport, store: InMemoryKeyValueStore())
    let flags = try await repository.fetch()
    #expect(Set(flags.keys) == Set(AppFeature.allCases.map(\.rawValue)))
    #expect(flags["credit_balance"] == true)
    #expect(flags["quiz"] == false)
    #expect(transport.requests.first?.value(forHTTPHeaderField: "Authorization") == "Bearer abc")
}

@Test("a key the app no longer knows is ignored")
func unknownKey() async throws {
    let transport = FakeTransport()
    transport.on("GET v1/features", .json(status: 200, body: #"{"features":{"cross_platform_demo":true,"quiz":true}}"#))
    let flags = try await makeRepository(transport, store: InMemoryKeyValueStore()).fetch()
    #expect(flags["quiz"] == true)
    #expect(AppFeature.allCases.map(\.rawValue).contains("cross_platform_demo") == false)
}

@Test("saved flags and overrides are read back, broken data reads as empty")
func savedFlags() throws {
    let store = InMemoryKeyValueStore()
    let repository = try makeRepository(FakeTransport(), store: store)
    #expect(repository.cached().isEmpty)
    repository.save(["quiz": true])
    repository.saveOverrides(["chatbot": false])
    #expect(try makeRepository(FakeTransport(), store: store).cached() == ["quiz": true])
    #expect(repository.overrides() == ["chatbot": false])
    repository.saveOverrides([:])
    #expect(store.string("feature_flags.overrides") == nil)
    store.set("not json", "feature_flags.values")
    #expect(repository.cached().isEmpty)
}

@Test("the installation id of an earlier heartbeat is reused unchanged")
func installationIdUnchanged() throws {
    let existing = InMemoryKeyValueStore(["heartbeat.installation_id": "OLD-ID"])
    #expect(HeartbeatRepositoryImpl.installationId(in: existing) == "OLD-ID")
    #expect(existing.string("heartbeat.installation_id") == "OLD-ID")
    let fresh = InMemoryKeyValueStore()
    let id = HeartbeatRepositoryImpl.installationId(in: fresh)
    #expect(HeartbeatRepositoryImpl.installationId(in: fresh) == id)
    #expect(id == id.lowercased())
}
