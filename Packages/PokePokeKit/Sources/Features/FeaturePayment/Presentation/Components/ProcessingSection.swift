import Localization
import SwiftUI

/// Dòng "đang xử lý thanh toán"; đặt trong `List`.
struct ProcessingSection: View {
    let follow: @MainActor () async -> Void

    var body: some View {
        Section {
            HStack(spacing: 12) {
                ProgressView()
                Text(L10n.string("payment_processing")).foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("payment_processing")
            .task { await follow() }
        }
    }
}
