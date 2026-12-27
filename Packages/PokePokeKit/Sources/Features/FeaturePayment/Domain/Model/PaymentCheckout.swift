import Foundation

/// Kết quả `POST v1/payments/orders`: giao dịch và link trang thanh toán.
public struct PaymentCheckout: Equatable, Sendable {
    public let payment: Payment
    public let url: URL
    public init(payment: Payment, url: URL) {
        self.payment = payment; self.url = url
    }
}
