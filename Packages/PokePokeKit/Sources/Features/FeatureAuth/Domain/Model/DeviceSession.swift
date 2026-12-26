import Foundation

/// Một thiết bị đang đăng nhập (GET v1/me/sessions).
public struct DeviceSession: Equatable, Sendable, Identifiable {
    public let id: String
    public let deviceName: String
    public let createdAt: Date
    public let lastUsedAt: Date
    public let isCurrent: Bool
    public init(id: String, deviceName: String, createdAt: Date, lastUsedAt: Date, isCurrent: Bool) {
        self.id = id; self.deviceName = deviceName; self.createdAt = createdAt; self.lastUsedAt = lastUsedAt
        self.isCurrent = isCurrent
    }
}
