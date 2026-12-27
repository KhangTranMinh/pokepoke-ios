/// Icon phụ đóng gói sẵn trong app (api.md §20). Thêm case: vẽ thêm bằng `scripts/make-icons.swift` và khai trong
/// `configs/*.xcconfig` (`make lint` kiểm). nil ở nơi dùng = icon mặc định.
public enum AppIcon: String, CaseIterable, Sendable {
    case fire, water, electric, dragon
}
