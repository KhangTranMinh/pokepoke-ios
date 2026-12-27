import Foundation
import Types

public protocol InAppRepository: Sendable {
    /// Tin đang chờ, ưu tiên giảm dần; tin thiếu field hoặc template lạ đã được bỏ (api.md §21.1).
    func messages() async throws(AppError) -> [InAppMessage]
    func send(_ pending: PendingInAppAction) async throws(AppError)
    /// nil = lỗi hoặc quá lâu: hiện tin không ảnh.
    func image(at url: URL) async -> Data?

    /// Công tắc "tin khuyến khích" (api.md §21.3).
    func promotionsEnabled() async throws(AppError) -> Bool
    func setPromotionsEnabled(_ enabled: Bool) async throws(AppError) -> Bool

    func history(userId: String) -> InAppHistory
    func saveHistory(_ history: InAppHistory, userId: String)
}
