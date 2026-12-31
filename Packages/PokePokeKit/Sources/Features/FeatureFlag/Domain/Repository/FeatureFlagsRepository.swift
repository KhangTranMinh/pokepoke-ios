import Types

/// Cờ tính năng (docs backend). Giá trị là `[key: bật]` đúng như server trả; key lạ giữ nguyên, app bỏ qua.
public protocol FeatureFlagsRepository: Sendable {
    /// GET v1/features (có Bearer nếu đã đăng nhập). Không tự lưu: store quyết định có dùng kết quả không.
    func fetch() async throws(AppError) -> [String: Bool]
    /// Bản đã lưu; chưa có / đọc lỗi → rỗng.
    func cached() -> [String: Bool]
    func save(_ flags: [String: Bool])
    /// Cờ bị ép trên máy (debug tool, chỉ Dev / QA ghi).
    func overrides() -> [String: Bool]
    func saveOverrides(_ flags: [String: Bool])
}
