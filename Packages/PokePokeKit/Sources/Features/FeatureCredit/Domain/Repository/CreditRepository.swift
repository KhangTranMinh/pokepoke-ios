import Types

/// Credit (docs backend). Số dư luôn là của server; bản lưu chỉ để hiện khi mất mạng.
public protocol CreditRepository: Sendable {
    /// GET v1/me/credit → số dư.
    func balance() async throws(AppError) -> Int
    /// GET v1/me/credit/entries (mới nhất trước). `cursor` = `nextCursor` của trang trước, nil = trang đầu.
    func entries(cursor: String?) async throws(AppError) -> CreditPage
    /// Số dư đã lưu của đúng `userId`; của user khác hoặc chưa có → nil.
    func savedBalance(userId: String) -> Int?
    func saveBalance(_ balance: Int, userId: String)
    func clearSavedBalance()
}
