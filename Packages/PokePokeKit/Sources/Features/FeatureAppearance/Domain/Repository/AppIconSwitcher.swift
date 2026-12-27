/// Icon của app trên máy. Bản thật bọc `UIApplication` (`AppShell/System`); test dùng fake.
@MainActor public protocol AppIconSwitcher {
    var isSupported: Bool { get }
    /// Id của icon đang đặt; nil = mặc định. Icon app không biết → một id không trùng `AppIcon` nào.
    var currentIconId: String? { get }
    /// iOS hiện thông báo mỗi lần gọi. false = không đổi được.
    func setIcon(_ icon: AppIcon?) async -> Bool
}
