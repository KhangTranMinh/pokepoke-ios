import Localization
import PaymentDomain
import SwiftUI

/// Kết quả thành công, dòng "đang xử lý" và lỗi tạo thanh toán; đặt trong `List`.
struct PaymentSections: View {
    let state: PaymentSectionsState
    let actions: PaymentSectionsActions

    var body: some View {
        if let result = state.result {
            Section { resultRows(result) }
        }
        if state.isProcessing {
            Section { processingRow }
        }
        if let failure = state.failure {
            Section {
                Label(L10n.string("payment_purchase_failed"), systemImage: "exclamationmark.circle")
                    .font(.headline)
                Text(verbatim: failure.error.message).foregroundStyle(.secondary)
                if failure.canRetry {
                    Button(L10n.string("ui_retry"), action: actions.retryPurchase)
                        .disabled(!state.canPurchase)
                        .accessibilityIdentifier("payment_retry")
                } else {
                    Button(L10n.string("designsystem_ok"), action: actions.dismissFailure)
                        .accessibilityIdentifier("payment_dismiss_failure")
                }
            }
        }
    }

    @ViewBuilder private func resultRows(_ payment: Payment) -> some View {
        Label(L10n.string("payment_succeeded"), systemImage: "checkmark.circle.fill").font(.headline)
        if let balance = payment.creditBalance {
            Text(L10n.string("payment_new_balance", countText(balance)))
        }
        Button(L10n.string("designsystem_ok"), action: actions.dismissResult)
            .accessibilityIdentifier("payment_dismiss_result")
    }

    private var processingRow: some View {
        HStack(spacing: 12) {
            ProgressView()
            Text(L10n.string("payment_processing")).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("payment_processing")
        .task { await actions.followProcessing() }
    }
}
