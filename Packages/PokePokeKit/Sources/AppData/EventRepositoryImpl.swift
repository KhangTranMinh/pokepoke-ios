import Core
import Domain
import Foundation
import Networking
import SwiftData
import os

/// Sự kiện (api.md §15): hàng chờ ở SwiftData, công tắc ở UserDefaults.
public struct EventRepositoryImpl: EventRepository {
    static let maximumBatchCount = 30
    static let maximumBodyBytes = 16 * 1024
    static let disabledKey = "analytics.sharing_disabled"

    struct Body: Encodable {
        struct Event: Encodable {
            struct Properties: Encodable {
                let screen: String?
                let pokemonId: Int?
                let topic: String?
            }
            let id: String
            let name: String
            let sessionId: String
            let seq: Int
            let occurredAt: String
            let properties: Properties
        }
        let events: [Event]
    }

    private let client: HTTPClient
    private let store: any KeyValueStore
    private let cache: EventCache
    private let log = Logger(subsystem: "pokepoke", category: "Events")

    public init(client: HTTPClient, store: any KeyValueStore, container: ModelContainer) {
        self.client = client
        self.store = store
        cache = EventCache(modelContainer: container)
    }

    public func add(_ event: UsageEvent, capacity: Int) async {
        do { try await cache.add(event, capacity: capacity) } catch { log.error("add: \(error)") }
    }

    public func pending() async -> [UsageEvent] {
        do {
            return try await cache.all()
        } catch {
            log.error("pending: \(error)")
            return []
        }
    }

    public func delete(ids: [String]) async -> Bool {
        do {
            try await cache.delete(ids: ids)
            return true
        } catch {
            log.error("delete: \(error)")
            return false
        }
    }

    public func clear() async {
        do { try await cache.clear() } catch { log.error("clear: \(error)") }
    }

    public func batch(from events: [UsageEvent]) -> [UsageEvent] {
        var batch = Array(events.prefix(Self.maximumBatchCount))
        while batch.count > 1, let body = try? Self.body(batch), body.count > Self.maximumBodyBytes { batch.removeLast() }
        return batch
    }

    public func send(_ events: [UsageEvent], authorized: Bool) async throws(AppError) {
        let body = try await appErrorOf { try Self.body(events) }
        try await client.send(HTTPRequest(.post, "v1/events", body: body, sendsToken: authorized))
    }

    public func isSharingDisabled() -> Bool { store.string(Self.disabledKey) == "true" }
    public func setSharingDisabled(_ disabled: Bool) { store.set(disabled ? "true" : nil, Self.disabledKey) }

    static func body(_ events: [UsageEvent]) throws -> Data {
        let time = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
        return try JSONCoding.encoder.encode(
            Body(
                events: events.map {
                    Body.Event(
                        id: $0.id, name: $0.name.rawValue, sessionId: $0.sessionId, seq: $0.seq,
                        occurredAt: $0.occurredAt.formatted(time),
                        properties: .init(screen: $0.screen?.rawValue, pokemonId: $0.pokemonId, topic: $0.topic))
                }))
    }
}
