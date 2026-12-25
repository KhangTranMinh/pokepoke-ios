import Foundation

/// Lý do thu tiền bị từ chối (api.md §19.2, §19.4). Mã lạ → `.other`.
public enum PaymentFailure: String, CaseIterable, Sendable {
    case cardDeclined = "card_declined"
    case insufficientFunds = "insufficient_funds"
    case cardExpired = "card_expired"
    case otpFailed = "otp_failed"
    case other

    public init?(code: String?) {
        guard let code else { return nil }
        self = PaymentFailure(rawValue: code) ?? .other
    }
}
