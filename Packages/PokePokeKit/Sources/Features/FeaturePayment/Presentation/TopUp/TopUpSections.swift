import SwiftUI

/// Phần nạp của trang Credit; đặt trong `List`.
public struct TopUpSections: View {
    let viewModel: TopUpViewModel

    public init(viewModel: TopUpViewModel) { self.viewModel = viewModel }

    public var body: some View {
        let payments = viewModel.payments
        TopUpContent(
            state: .init(
                packs: viewModel.packs, phase: viewModel.phase, purchase: .init(payments, forPlan: false),
                showsPacks: viewModel.showsPacks),
            actions: .init(
                purchase: { pack in Task { await viewModel.purchase(pack) } },
                followProcessing: { await payments.followProcessing() },
                reload: { Task { await viewModel.load() } }))
    }
}
