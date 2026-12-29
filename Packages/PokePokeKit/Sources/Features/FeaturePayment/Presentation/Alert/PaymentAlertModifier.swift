import Localization
import SwiftUI

extension View {
    /// Alert thành công / lỗi mua, gắn ở gốc app (hiện trên mọi màn).
    public func paymentAlerts(_ presenter: PaymentAlertPresenter) -> some View {
        modifier(PaymentAlertModifier(presenter: presenter))
    }
}

struct PaymentAlertModifier: ViewModifier {
    let presenter: PaymentAlertPresenter

    func body(content: Content) -> some View {
        content
            // Đổi cái cần báo, hoặc alert bị đóng mà chưa bấm nút: chạy lại.
            .task(id: TaskKey(next: presenter.next, isShown: presenter.current != nil)) { await presenter.present() }
            .alert(
                title,
                isPresented: Binding(get: { presenter.current != nil }, set: { if !$0 { presenter.hidden() } }),
                presenting: presenter.current
            ) { alert in
                buttons(alert)
            } message: { alert in
                switch alert {
                case .success(let success):
                    if let message = paymentSuccessMessage(success) { Text(verbatim: message) }
                case .failure(let failure):
                    Text(verbatim: failure.error.message)
                }
            }
    }

    private struct TaskKey: Equatable {
        let next: PaymentAlert?
        let isShown: Bool
    }

    private var title: String {
        switch presenter.current {
        case .failure: L10n.string("payment_purchase_failed")
        case .success, nil: L10n.string("payment_succeeded")
        }
    }

    @ViewBuilder private func buttons(_ alert: PaymentAlert) -> some View {
        switch alert {
        case .success:
            Button(L10n.string("designsystem_ok"), action: presenter.acknowledge)
        case .failure(let failure) where failure.canRetry:
            Button(L10n.string("ui_retry")) { Task { await presenter.retry(failure) } }
            Button(L10n.string("designsystem_cancel"), role: .cancel, action: presenter.cancel)
        case .failure:
            Button(L10n.string("designsystem_ok"), role: .cancel, action: presenter.cancel)
        }
    }
}
