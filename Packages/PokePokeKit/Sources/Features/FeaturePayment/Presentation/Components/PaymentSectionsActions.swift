import PaymentDomain

struct PaymentSectionsActions {
    var retryPurchase: () -> Void = {}
    var dismissFailure: () -> Void = {}
    var continuePayment: () -> Void = {}
    var check: () -> Void = {}
    var dismissResult: () -> Void = {}

    init() {}

    @MainActor init(_ store: PaymentStore, retryPurchase: @escaping () -> Void) {
        self.retryPurchase = retryPurchase
        dismissFailure = { store.dismissFailure() }
        continuePayment = { store.openPage() }
        check = { Task { await store.refresh() } }
        dismissResult = { store.dismissResult() }
    }
}
