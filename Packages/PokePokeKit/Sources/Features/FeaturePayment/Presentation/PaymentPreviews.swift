import Foundation
import Localization
import PaymentDomain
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
    PaymentTransaction(
        id: "3", kind: .refund, productId: "credit_300", amountVnd: -25000, status: .succeeded, cardLast4: "0103",
        credits: -300, createdAt: Date(timeIntervalSince1970: 1_798_200_000)),
    PaymentTransaction(
        id: "2", kind: .topup, productId: "credit_300", amountVnd: 25000, status: .failed,
        failure: .insufficientFunds, cardLast4: "0806", credits: 300,
        createdAt: Date(timeIntervalSince1970: 1_798_100_000)),
    PaymentTransaction(
        id: "1", kind: .topup, productId: "credit_300", amountVnd: 25000, status: .succeeded, cardLast4: "0103",
        credits: 300, createdAt: Date(timeIntervalSince1970: 1_798_000_000)),
]

private func topUp(_ state: TopUpContent.State) -> some View {
    List { TopUpContent(state: state, actions: .init()) }
}

#Preview("Top up") { topUp(.init(packs: previewPacks)) }
#Preview("Top up unfinished dark") {
    topUp(
        .init(
            packs: previewPacks,
            payment: .init(
                pending: previewPending,
                latest: Payment(
                    id: "p1", productId: "credit_300", amountVnd: 25000, status: .pending,
                    lastFailure: .cardDeclined)))
    )
    .preferredColorScheme(.dark)
}
#Preview("Top up succeeded large text") {
    topUp(
        .init(
            packs: previewPacks,
            payment: .init(
                result: Payment(
                    id: "p1", productId: "credit_300", amountVnd: 25000, status: .succeeded, creditBalance: 320)))
    )
    .dynamicTypeSize(.accessibility3)
}
#Preview("Transactions") {
    TransactionList(items: previewTransactions, nextCursor: nil, loadMoreError: nil, loadMore: {}, retry: {})
}
#Preview("Transaction filter") { TransactionFilterPicker(selected: .constant(.topup)) }
#Preview("Transactions dark large text") {
    TransactionList(items: previewTransactions, nextCursor: "c", loadMoreError: .noConnection, loadMore: {}, retry: {})
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility3)
}
