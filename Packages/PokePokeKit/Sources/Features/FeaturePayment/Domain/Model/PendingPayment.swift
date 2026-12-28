/// Thanh toán chưa có kết quả, lưu trên máy để hỏi lại sau khi app bị tắt. Gắn với một user.
public struct PendingPayment: Equatable, Sendable, Codable {
    public let userId: String
    public let paymentId: String
    public init(userId: String, paymentId: String) {
        self.userId = userId; self.paymentId = paymentId
    }
}
