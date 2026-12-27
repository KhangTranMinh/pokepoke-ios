import CreditDomain
import Foundation
import SwiftUI

private let previewEntries = [
    CreditEntry(
        id: 42, amount: -1, balanceAfter: 69, reason: .chatbotQuestion, createdAt: Date(timeIntervalSince1970: 1_798_000_000)),
    CreditEntry(
        id: 17, amount: 20, balanceAfter: 20, reason: .welcome, createdAt: Date(timeIntervalSince1970: 1_797_000_000)),
]

#Preview("Credit") {
    CreditContent(balance: 69) {}
}

#Preview("Credit history") {
    CreditHistoryContent(phase: .loaded, items: previewEntries)
}

#Preview("Credit history error dark") {
    CreditHistoryContent(phase: .failed(.noConnection), items: [])
        .preferredColorScheme(.dark)
}
