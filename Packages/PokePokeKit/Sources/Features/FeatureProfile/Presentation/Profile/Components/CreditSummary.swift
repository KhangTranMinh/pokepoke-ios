/// Nội dung hàng Credit; nil ở `ProfileContent` = ẩn.
struct CreditSummary {
    /// nil = chưa biết hoặc không được hiện.
    let balance: Int?
    let isStale: Bool
    var hasPending = false
}
