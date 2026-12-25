import Core
import Domain
import Foundation
import SwiftData

/// Một sự kiện đang chờ gửi. Chỉ dùng bên trong `EventCache`.
@Model
final class CachedEvent {
    @Attribute(.unique) var id: String
    /// Thứ tự vào hàng (đồng hồ máy có thể bị chỉnh nên không xếp theo `occurredAt`).
    var order: Int
    var name: String
    var sessionId: String
    var seq: Int
    var occurredAt: Date
    var userId: String?
    var screen: String?
    var pokemonId: Int?
    var topic: String?

    init(_ event: UsageEvent, order: Int) {
        id = event.id
        self.order = order
        name = event.name.rawValue
        sessionId = event.sessionId
        seq = event.seq
        occurredAt = event.occurredAt
        userId = event.userId
        screen = event.screen?.rawValue
        pokemonId = event.pokemonId
        topic = event.topic
    }

    /// nil = tên không còn được hỗ trợ.
    var model: UsageEvent? {
        guard let name = UsageEventName(rawValue: name) else { return nil }
        return UsageEvent(
            id: id, name: name, sessionId: sessionId, seq: seq, occurredAt: occurredAt, userId: userId,
            screen: screen.flatMap(AppScreen.init(rawValue:)), pokemonId: pokemonId, topic: topic)
    }
}

@ModelActor
actor EventCache {
    func add(_ event: UsageEvent, capacity: Int) async throws {
        var newest = FetchDescriptor<CachedEvent>(sortBy: [SortDescriptor(\.order, order: .reverse)])
        newest.fetchLimit = 1
        let order = (try modelContext.fetch(newest).first?.order ?? 0) + 1
        modelContext.insert(CachedEvent(event, order: order))
        let extra = try modelContext.fetchCount(FetchDescriptor<CachedEvent>()) - capacity
        if extra > 0 {
            var oldest = FetchDescriptor<CachedEvent>(sortBy: [SortDescriptor(\.order)])
            oldest.fetchLimit = extra
            for row in try modelContext.fetch(oldest) { modelContext.delete(row) }
        }
        try modelContext.save()
    }

    func all() async throws -> [UsageEvent] {
        try modelContext.fetch(FetchDescriptor<CachedEvent>(sortBy: [SortDescriptor(\.order)])).compactMap(\.model)
    }

    func delete(ids: [String]) async throws {
        try modelContext.delete(model: CachedEvent.self, where: #Predicate { ids.contains($0.id) })
        try modelContext.save()
    }

    func clear() async throws {
        try modelContext.delete(model: CachedEvent.self)
        try modelContext.save()
    }
}
