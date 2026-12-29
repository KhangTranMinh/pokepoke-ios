import PaymentDomain

/// Phần của `PaymentStore` mà danh sách gói ở trang Credit và màn gói cùng vẽ.
struct PurchaseState {
    var buyingProductId: String?
    /// Đang xử lý một thanh toán thuộc màn này.
    var isProcessing = false
    var canPurchase = true

    init(buyingProductId: String? = nil, isProcessing: Bool = false, canPurchase: Bool = true) {
        self.buyingProductId = buyingProductId; self.isProcessing = isProcessing; self.canPurchase = canPurchase
    }

    /// `forPlan`: màn gói; false = trang Credit.
    @MainActor init(_ store: PaymentStore, forPlan: Bool) {
        self.init(
            buyingProductId: store.buyingProductId, isProcessing: store.processing?.isPlan == forPlan,
            canPurchase: store.canPurchase)
    }
}
