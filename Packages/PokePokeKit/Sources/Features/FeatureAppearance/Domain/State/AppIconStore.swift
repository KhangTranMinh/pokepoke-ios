/// Giữ icon của app theo `effective.iconId` (docs backend). iOS hiện thông báo mỗi lần đổi, nên chỉ gọi hệ thống khi
/// icon cần khác icon đang đặt, app đang active, và quyền lợi đã được server xác nhận trong lần chạy này
/// (hoặc đã đăng xuất). Đổi lỗi: không thử lại cho tới khi app xuống nền rồi mở lại, hoặc user chọn lại.
@MainActor public final class AppIconStore {
    private struct Target: Equatable {
        let icon: AppIcon?
    }

    private let switcher: any AppIconSwitcher
    private let appearance: AppearanceStore
    private let isSignedIn: @MainActor () -> Bool
    private let isEnabled: @MainActor () -> Bool
    private var isActive = false
    private var isSyncing = false
    private var failed: Target?

    public init(
        switcher: any AppIconSwitcher, appearance: AppearanceStore, isSignedIn: @escaping @MainActor () -> Bool,
        isEnabled: @escaping @MainActor () -> Bool
    ) {
        self.switcher = switcher
        self.appearance = appearance
        self.isSignedIn = isSignedIn
        self.isEnabled = isEnabled
    }

    public var isSupported: Bool { switcher.isSupported }

    public func becameActive() { isActive = true }
    public func resignedActive() { isActive = false }

    public func enteredBackground() {
        isActive = false
        failed = nil  // lần mở sau thử lại
    }

    /// User bấm lại mục đang hưởng: thử lại ngay.
    public func retry() async {
        failed = nil
        await sync()
    }

    public func sync() async {
        // Vòng đang chạy đọc lại đích sau mỗi lần gọi.
        guard !isSyncing else { return }
        isSyncing = true
        defer { isSyncing = false }
        while isActive, let target = wanted, target.icon?.rawValue != switcher.currentIconId, target != failed {
            guard await switcher.setIcon(target.icon) else {
                failed = target
                continue  // đích đã đổi trong lúc chờ thì vẫn thử đích mới
            }
            failed = nil
            if target.icon?.rawValue != switcher.currentIconId { break }  // hệ thống không đổi: không lặp
        }
    }

    /// nil = không đụng tới.
    private var wanted: Target? {
        guard switcher.isSupported else { return nil }
        // Đăng xuất: về mặc định kể cả khi cờ tắt (chỉ gỡ cái app đã đặt).
        guard isSignedIn() else { return Target(icon: nil) }
        guard isEnabled(), let confirmed = appearance.confirmed else { return nil }
        return Target(icon: confirmed.effective.iconId.flatMap(AppIcon.init(rawValue:)))
    }
}
