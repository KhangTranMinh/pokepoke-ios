import PaymentDomain

/// Phần thanh toán mà màn nạp và màn gói cùng vẽ.
struct PaymentSectionsState {
    var result: Payment?
    var failure: PurchaseFailure?
    var buyingProductId: String?
    /// Đang xử lý một thanh toán thuộc màn này.
    var isProcessing = false
    var canPurchase = true

    init(
        result: Payment? = nil, failure: PurchaseFailure? = nil, buyingProductId: String? = nil,
        isProcessing: Bool = false, canPurchase: Bool = true
    ) {
        self.result = result; self.failure = failure; self.buyingProductId = buyingProductId
        self.isProcessing = isProcessing; self.canPurchase = canPurchase
    }

    /// `forPlan`: màn gói; false = trang Credit.
    @MainActor init(_ store: PaymentStore, forPlan: Bool) {
        self.init(
            result: store.result, failure: store.purchaseFailure, buyingProductId: store.buyingProductId,
            isProcessing: store.processing?.isPlan == forPlan, canPurchase: store.canPurchase)
    }
}
