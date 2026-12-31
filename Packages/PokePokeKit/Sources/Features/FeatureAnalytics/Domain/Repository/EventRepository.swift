import Types

/// Hàng chờ sự kiện trên máy và `POST v1/events` (docs backend).
public protocol EventRepository: Sendable {
    /// Thêm vào cuối hàng; quá `capacity` thì bỏ cái cũ nhất. Lỗi lưu chỉ ghi log.
    func add(_ event: UsageEvent, capacity: Int) async
    /// Cả hàng, cũ nhất trước.
    func pending() async -> [UsageEvent]
    /// false = không xóa được (người gọi phải dừng, không gửi lại ngay).
    func delete(ids: [String]) async -> Bool
    func clear() async
    /// Phần đầu của `events` vừa một lần gửi: tối đa 30 sự kiện và 16 KB.
    func batch(from events: [UsageEvent]) -> [UsageEvent]
    /// `authorized = false`: không kèm Bearer, không refresh, không đăng xuất.
    func send(_ events: [UsageEvent], authorized: Bool) async throws(AppError)
    /// Công tắc "Chia sẻ dữ liệu sử dụng" (mặc định bật).
    func isSharingDisabled() -> Bool
    func setSharingDisabled(_ disabled: Bool)
}
