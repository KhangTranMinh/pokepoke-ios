/// Thanh toán vừa thành công, chờ báo cho user. `credits` chỉ biết khi là gói credit app vừa bấm mua.
public struct PaymentSuccess: Equatable, Sendable {
    public let payment: Payment
    public let credits: Int?
    public init(payment: Payment, credits: Int? = nil) {
        self.payment = payment; self.credits = credits
    }
}
