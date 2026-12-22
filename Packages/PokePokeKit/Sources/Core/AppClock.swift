import Foundation

// MARK: - Clock (tên AppClock để không trùng protocol `Clock` của Swift)

public protocol AppClock: Sendable { func now() -> Date }
public struct SystemClock: AppClock {
    public init() {}
    public func now() -> Date { Date() }
}
