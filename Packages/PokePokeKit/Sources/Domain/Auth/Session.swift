import Foundation

/// Tài khoản đang đăng nhập trên máy này (không chứa token).
public struct Session: Equatable, Sendable {
    public let userId: String
    public let email: String
    public let displayName: String
    public let loggedInAt: Date
    public init(userId: String, email: String, displayName: String, loggedInAt: Date) {
        self.userId = userId; self.email = email; self.displayName = displayName; self.loggedInAt = loggedInAt
    }
}
