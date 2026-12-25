import Synchronization

/// Id phiên sử dụng hiện tại (header `X-Session-Id`, api.md §15.2). `EventTracker` ghi, `HTTPClient` đọc ở mọi luồng.
/// nil = không gửi header (user tắt chia sẻ dữ liệu).
public final class UsageSessionID: Sendable {
    private let value = Mutex<String?>(nil)
    public init() {}
    public var current: String? { value.withLock { $0 } }
    public func set(_ id: String?) { value.withLock { $0 = id } }
}
