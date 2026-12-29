import PaymentDomain

/// Một alert thanh toán tại một thời điểm.
public enum PaymentAlert: Equatable, Sendable {
    case success(PaymentSuccess)
    case failure(PurchaseFailure)
}
