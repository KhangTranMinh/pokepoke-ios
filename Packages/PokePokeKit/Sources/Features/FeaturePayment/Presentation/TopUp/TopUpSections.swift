import SwiftUI

/// Phần nạp của trang Credit; đặt trong `List`.
public struct TopUpSections: View {
    let viewModel: TopUpViewModel

    public init(viewModel: TopUpViewModel) { self.viewModel = viewModel }

    public var body: some View {
        let payments = viewModel.payments
        TopUpContent(
            state: .init(
                packs: viewModel.packs, phase: viewModel.phase, payment: .init(payments, forPlan: false),
                showsPacks: viewModel.showsPacks),
            actions: .init(
                purchase: { pack in Task { await viewModel.purchase(pack) } },
                payment: .init(payments, retryPurchase: { Task { await payments.retryPurchase() } }),
                reload: { Task { await viewModel.load() } }))
    }
}
