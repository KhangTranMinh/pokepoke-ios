import AppearanceDomain

/// MainActor như giao thức. `succeeds = false`: mọi lần đổi đều lỗi.
@MainActor public final class FakeAppIconSwitcher: AppIconSwitcher {
    public var isSupported: Bool
    public var currentIconId: String?
    public var succeeds = true
    /// Giữ lần gọi tiếp theo cho tới khi mở.
    public var gate: Gate?
    /// Icon của từng lần gọi (nil = mặc định).
    public private(set) var calls: [AppIcon?] = []

    nonisolated public init(isSupported: Bool = true, currentIconId: String? = nil) {
        self.isSupported = isSupported
        self.currentIconId = currentIconId
    }

    public func setIcon(_ icon: AppIcon?) async -> Bool {
        calls.append(icon)
        await gate?.wait()
        if succeeds { currentIconId = icon?.rawValue }
        return succeeds
    }
}
