import Foundation
import Types

public protocol InAppMessageRepository: Sendable {
    /// Tin đang chờ, ưu tiên giảm dần; tin thiếu field hoặc template lạ đã được bỏ (docs backend).
    func messages() async throws(AppError) -> [InAppMessage]
    func send(_ pending: PendingInAppMessageAction) async throws(AppError)
    /// nil = lỗi hoặc quá lâu: hiện tin không ảnh.
    func image(at url: URL) async -> Data?

    /// Công tắc "tin khuyến khích" (docs backend).
    func promotionsEnabled() async throws(AppError) -> Bool
    func setPromotionsEnabled(_ enabled: Bool) async throws(AppError) -> Bool

    func history(userId: String) -> InAppMessageHistory
    func saveHistory(_ history: InAppMessageHistory, userId: String)
}
