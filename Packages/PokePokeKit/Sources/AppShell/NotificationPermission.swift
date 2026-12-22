import UserNotifications

/// Quyền hiển thị notification (navigation.md §3). Bản thật bọc `UNUserNotificationCenter`; test dùng fake.
public protocol NotificationPermission: Sendable {
    /// Hiện hộp thoại xin quyền hệ thống (alert, sound, badge). Lỗi bỏ qua.
    func request() async
    /// `true` khi đã được cấp (authorized / provisional / ephemeral). I14 (heartbeat) dùng cho `pushEnabled`.
    func isAuthorized() async -> Bool
}

public struct LiveNotificationPermission: NotificationPermission {
    public init() {}

    public func request() async {
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
    }

    public func isAuthorized() async -> Bool {
        switch await UNUserNotificationCenter.current().notificationSettings().authorizationStatus {
        case .authorized, .provisional, .ephemeral: true
        default: false
        }
    }
}

/// UI test (`-uitest-reset`): không bao giờ hiện hộp thoại hệ thống, nếu không nó chặn mọi UI test sau onboarding.
public struct NoNotificationPermission: NotificationPermission {
    public init() {}
    public func request() async {}
    public func isAuthorized() async -> Bool { false }
}
