/// Kết quả `PUT v1/me/appearance`.
public enum AppearanceUpdateOutcome: Equatable, Sendable {
    case saved(Appearance)
    /// `403 plan_required`: gói nhỏ nhất dùng được phần vừa đổi. Không có gì được lưu.
    case planRequired(String?)
}
