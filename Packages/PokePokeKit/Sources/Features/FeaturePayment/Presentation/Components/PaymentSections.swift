import Localization
import PaymentDomain
import SwiftUI

/// Kết quả, giao dịch đang chờ và lỗi tạo thanh toán; đặt trong `List`.
struct PaymentSections: View {
    let state: PaymentSectionsState
    let actions: PaymentSectionsActions

    var body: some View {
        if let result = state.result {
            Section { resultRows(result) }
        }
        if state.pending != nil {
            Section { pendingRows }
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
        switch payment.status {
        case .succeeded:
            Label(L10n.string("payment_succeeded"), systemImage: "checkmark.circle.fill").font(.headline)
            if let balance = payment.creditBalance {
                Text(L10n.string("payment_new_balance", countText(balance)))
            }
        case .canceled:
            Label(L10n.string("payment_canceled"), systemImage: "xmark.circle").font(.headline)
            // Mua gói mà không có lý do từ chối: server không thu vì đã có gói (api.md §19.2), hoặc user tự hủy.
            if planNameText(payment.productId) != nil, payment.lastFailure == nil {
                Text(L10n.string("payment_plan_not_charged")).foregroundStyle(.secondary)
            }
        default:
            Label(L10n.string("payment_expired"), systemImage: "clock.badge.xmark").font(.headline)
        }
        if payment.status != .succeeded, let failure = payment.lastFailure {
            Text(verbatim: paymentFailureText(failure)).foregroundStyle(.secondary)
        }
        Button(L10n.string("designsystem_ok"), action: actions.dismissResult)
            .accessibilityIdentifier("payment_dismiss_result")
    }

    @ViewBuilder private var pendingRows: some View {
        if state.latest?.status == .processing {
            Label(L10n.string("payment_processing"), systemImage: "hourglass").font(.headline)
            Text(L10n.string("payment_processing_message")).foregroundStyle(.secondary)
        } else if state.latest == nil && !state.checkFailed {
            Label(L10n.string("payment_checking"), systemImage: "arrow.clockwise").font(.headline)
        } else {
            Label(L10n.string("payment_unfinished"), systemImage: "creditcard").font(.headline)
            if let failure = state.latest?.lastFailure {
                Text(verbatim: paymentFailureText(failure)).foregroundStyle(.secondary)
            }
        }
        if state.checkFailed {
            Text(L10n.string("payment_check_failed")).foregroundStyle(.secondary)
        }
        if state.latest?.status != .processing {
            Button(L10n.string("payment_continue"), action: actions.continuePayment)
                .accessibilityIdentifier("payment_continue")
        }
        Button(action: actions.check) {
            HStack {
                Text(L10n.string("payment_check_again"))
                if state.isChecking {
                    Spacer()
                    ProgressView()
                }
            }
        }
        .disabled(state.isChecking)
        .accessibilityIdentifier("payment_check_again")
    }
}
