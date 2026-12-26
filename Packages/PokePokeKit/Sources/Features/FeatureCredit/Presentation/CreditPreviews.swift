import CreditDomain
import Foundation
import SwiftUI

private let previewEntries = [
    CreditEntry(
        id: 42, amount: -1, balanceAfter: 69, reason: .chatQuestion, createdAt: Date(timeIntervalSince1970: 1_798_000_000)),
    CreditEntry(
        id: 17, amount: 20, balanceAfter: 20, reason: .welcome, createdAt: Date(timeIntervalSince1970: 1_797_000_000)),
]

#Preview("Credit history") {
    CreditHistoryList(
        items: previewEntries, nextCursor: nil, loadMoreError: nil, loadMore: {}, retry: {})
}

#Preview("Credit history error dark") {
    CreditHistoryList(
        items: previewEntries, nextCursor: "c", loadMoreError: .noConnection, loadMore: {}, retry: {}
    )
    .preferredColorScheme(.dark)
}
