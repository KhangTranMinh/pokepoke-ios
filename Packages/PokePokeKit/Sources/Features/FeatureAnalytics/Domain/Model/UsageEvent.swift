import Foundation
import Types

/// Sự kiện client được gửi (api.md §15.3).
public enum UsageEventName: String, Sendable {
    case appOpened = "app_opened"
    case screenViewed = "screen_viewed"
    case pushOpened = "push_opened"
}

/// Một sự kiện trong hàng chờ. Chỉ chứa giá trị cố định của app và id số: không có gì user nhập.
public struct UsageEvent: Equatable, Sendable, Identifiable {
    public let id: String
    public let name: UsageEventName
    public let sessionId: String
    public let seq: Int
    public let occurredAt: Date
    /// User đang đăng nhập lúc xảy ra; nil = chưa đăng nhập. Không gửi lên server: chỉ để chọn kèm Bearer hay không.
    public let userId: String?
    public let screen: ScreenName?
    public let pokemonId: Int?
    public let topic: String?

    public init(
        id: String, name: UsageEventName, sessionId: String, seq: Int, occurredAt: Date, userId: String?,
        screen: ScreenName? = nil, pokemonId: Int? = nil, topic: String? = nil
    ) {
        self.id = id; self.name = name; self.sessionId = sessionId; self.seq = seq; self.occurredAt = occurredAt
        self.userId = userId; self.screen = screen; self.pokemonId = pokemonId; self.topic = topic
    }
}
