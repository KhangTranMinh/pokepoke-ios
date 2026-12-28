import PaymentDomain

struct PaymentSectionsActions {
    var retryPurchase: () -> Void = {}
    var dismissFailure: () -> Void = {}
    var dismissResult: () -> Void = {}
    /// Chạy chừng nào dòng "đang xử lý" còn hiện.
    var followProcessing: @MainActor () async -> Void = {}

    init() {}

    @MainActor init(_ store: PaymentStore, retryPurchase: @escaping () -> Void) {
        self.retryPurchase = retryPurchase
        dismissFailure = { store.dismissFailure() }
        dismissResult = { store.dismissResult() }
        followProcessing = { await store.followProcessing() }
    }
}
