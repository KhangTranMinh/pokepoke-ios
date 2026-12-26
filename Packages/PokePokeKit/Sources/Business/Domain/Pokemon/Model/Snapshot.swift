import Foundation

/// Dữ liệu + cờ "đang hiện cache vì mất mạng".
public struct Snapshot<Value: Sendable>: Sendable {
    public let value: Value
    public let isOffline: Bool
    public init(_ value: Value, isOffline: Bool) { self.value = value; self.isOffline = isOffline }
}

extension Snapshot: Equatable where Value: Equatable {}
