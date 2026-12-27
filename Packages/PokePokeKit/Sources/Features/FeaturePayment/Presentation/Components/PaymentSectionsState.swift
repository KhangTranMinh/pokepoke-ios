import PaymentDomain

/// Phần thanh toán mà màn nạp và màn gói cùng vẽ.
struct PaymentSectionsState {
    var pending: PendingPayment?
    var latest: Payment?
    var result: Payment?
    var failure: PurchaseFailure?
    var buyingProductId: String?
    var isChecking = false
    var checkFailed = false
    var canPurchase = true

    init(
        pending: PendingPayment? = nil, latest: Payment? = nil, result: Payment? = nil,
        failure: PurchaseFailure? = nil, buyingProductId: String? = nil, isChecking: Bool = false,
        checkFailed: Bool = false, canPurchase: Bool = true
    ) {
        self.pending = pending; self.latest = latest; self.result = result; self.failure = failure
        self.buyingProductId = buyingProductId; self.isChecking = isChecking; self.checkFailed = checkFailed
        self.canPurchase = canPurchase
    }

    @MainActor init(_ store: PaymentStore) {
        self.init(
            pending: store.pending, latest: store.latest, result: store.result, failure: store.purchaseFailure,
            buyingProductId: store.buyingProductId, isChecking: store.isChecking, checkFailed: store.checkFailed,
            canPurchase: store.canPurchase)
    }
}
