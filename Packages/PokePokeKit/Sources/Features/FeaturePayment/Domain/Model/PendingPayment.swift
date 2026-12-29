/// Thanh toán chưa có kết quả, lưu trên máy để hỏi lại sau khi app bị tắt. Gắn với một user.
public struct PendingPayment: Equatable, Sendable, Codable {
    public let userId: String
    public let paymentId: String
    /// Số credit của gói đã bấm mua (câu trả lời của server không có); nil = mua gói hoặc không biết.
    public let credits: Int?
    public init(userId: String, paymentId: String, credits: Int? = nil) {
        self.userId = userId; self.paymentId = paymentId; self.credits = credits
    }
}
