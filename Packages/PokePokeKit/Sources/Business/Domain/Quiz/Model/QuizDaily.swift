import Foundation

/// Lượt trong ngày, do server quyết; `used` có thể lớn hơn `limit`.
public struct QuizDaily: Equatable, Sendable {
    public let limit: Int
    public let used: Int
    public let resetsAt: Date
    public init(limit: Int, used: Int, resetsAt: Date) { self.limit = limit; self.used = used; self.resetsAt = resetsAt }
}
