import AnalyticsDomain
import Foundation
import SwiftData
import Types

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
            screen: screen.flatMap(ScreenName.init(rawValue:)), pokemonId: pokemonId, topic: topic)
    }
}
