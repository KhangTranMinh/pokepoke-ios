import CreditDomain
import Foundation
import SwiftUI

private let previewEntries = [
    CreditEntry(
        id: 42, amount: -1, balanceAfter: 69, reason: .chatQuestion, createdAt: Date(timeIntervalSince1970: 1_798_000_000)),
    CreditEntry(
        id: 17, amount: 20, balanceAfter: 20, reason: .welcome, createdAt: Date(timeIntervalSince1970: 1_797_000_000)),
]

#Preview("Credit") {
    CreditContent(state: .init(balance: 69, items: previewEntries), actions: .init()) {}
}

#Preview("Credit history error dark") {
    CreditContent(state: .init(balance: 69, isStale: true, phase: .failed(.noConnection)), actions: .init()) {}
        .preferredColorScheme(.dark)
}
