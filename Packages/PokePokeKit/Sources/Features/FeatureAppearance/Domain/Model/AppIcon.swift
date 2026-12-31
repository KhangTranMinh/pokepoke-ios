/// Icon phụ đóng gói sẵn trong app (docs backend). Thêm case: vẽ thêm bằng `scripts/make-icons.swift` và khai trong
/// `configs/*.xcconfig` (`make lint` kiểm). nil ở nơi dùng = icon mặc định.
public enum AppIcon: String, CaseIterable, Sendable {
    case fire, water, electric, dragon
}
