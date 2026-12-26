import Foundation
import Localization
import ShopDomain
import SwiftUI
import Types

let previewPacks = [
    CreditPack(id: "credit_100", credits: 100, priceVnd: 10000),
    CreditPack(id: "credit_300", credits: 300, priceVnd: 25000),
    CreditPack(id: "credit_1000", credits: 1000, priceVnd: 70000),
]

private let previewPending = PendingPayment(
    userId: "u1", paymentId: "p1", productId: "credit_300", checkoutURL: URL(fileURLWithPath: "/pay"))

let previewTransactions = [
    StoreTransaction(
        id: "3", kind: .refund, productId: "credit_300", amountVnd: -25000, status: .succeeded, cardLast4: "0103",
        credits: -300, createdAt: Date(timeIntervalSince1970: 1_798_200_000)),
    StoreTransaction(
        id: "2", kind: .topup, productId: "credit_300", amountVnd: 25000, status: .failed,
        failure: .insufficientFunds, cardLast4: "0806", credits: 300,
        createdAt: Date(timeIntervalSince1970: 1_798_100_000)),
    StoreTransaction(
        id: "1", kind: .topup, productId: "credit_300", amountVnd: 25000, status: .succeeded, cardLast4: "0103",
        credits: 300, createdAt: Date(timeIntervalSince1970: 1_798_000_000)),
]

private func store(_ state: ShopContent.State) -> some View {
    NavigationStack {
        ShopContent(state: state, actions: .init()).navigationTitle(L10n.string("store_title"))
    }
}

#Preview("Store") { store(.init(balance: 20, packs: previewPacks)) }
#Preview("Store unfinished dark") {
    store(
        .init(
            balance: 20, packs: previewPacks, pending: previewPending,
            latest: Payment(
                id: "p1", productId: "credit_300", amountVnd: 25000, status: .pending, lastFailure: .cardDeclined))
    )
    .preferredColorScheme(.dark)
}
#Preview("Store succeeded large text") {
    store(
        .init(
            balance: 320, packs: previewPacks,
            result: Payment(
                id: "p1", productId: "credit_300", amountVnd: 25000, status: .succeeded, creditBalance: 320))
    )
    .dynamicTypeSize(.accessibility3)
}
#Preview("Transactions") {
    TransactionList(items: previewTransactions, nextCursor: nil, loadMoreError: nil, loadMore: {}, retry: {})
}
#Preview("Transactions dark large text") {
    TransactionList(items: previewTransactions, nextCursor: "c", loadMoreError: .noConnection, loadMore: {}, retry: {})
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility3)
}
