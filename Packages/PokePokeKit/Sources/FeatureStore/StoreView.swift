import AppState
import Core
import DesignSystem
import Domain
import Localization
import SwiftUI

public struct StoreView: View {
    let viewModel: StoreViewModel
    let openTransactions: () -> Void

    public init(viewModel: StoreViewModel, openTransactions: @escaping () -> Void) {
        self.viewModel = viewModel
        self.openTransactions = openTransactions
    }

    public var body: some View {
        content
            .navigationTitle(L10n.string("store_title"))
            .task { await viewModel.start() }
    }

    @ViewBuilder private var content: some View {
        switch viewModel.phase {
        case .loading where viewModel.payments.pending == nil && viewModel.payments.result == nil:
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let error) where viewModel.payments.pending == nil && viewModel.payments.result == nil:
            ErrorView(error: error) { Task { await viewModel.load() } }
        default:
            let payments = viewModel.payments
            StoreContent(
                state: .init(
                    balance: viewModel.balance, packs: viewModel.packs, phase: viewModel.phase,
                    pending: payments.pending, latest: payments.latest, result: payments.result,
                    buyingProductId: payments.buyingProductId, failure: payments.purchaseFailure,
                    isChecking: payments.isChecking, checkFailed: payments.checkFailed, canPurchase: payments.canPurchase),
                actions: .init(
                    purchase: { pack in Task { await viewModel.purchase(pack) } },
                    retryPurchase: { Task { await payments.retryPurchase() } },
                    continuePayment: { payments.openPage() },
                    check: { Task { await payments.refresh() } },
                    dismissResult: { payments.dismissResult() },
                    reload: { Task { await viewModel.load() } },
                    openTransactions: openTransactions)
            )
            .refreshable { await viewModel.start() }
        }
    }
}

/// Không biết ViewModel → preview được.
struct StoreContent: View {
    struct State {
        var balance: Int?
        var packs: [CreditPack] = []
        var phase: StoreViewModel.Phase = .loaded
        var pending: PendingPayment?
        var latest: Payment?
        var result: Payment?
        var buyingProductId: String?
        var failure: PurchaseFailure?
        var isChecking = false
        var checkFailed = false
        var canPurchase = true
    }

    struct Actions {
        var purchase: (CreditPack) -> Void = { _ in }
        var retryPurchase: () -> Void = {}
        var continuePayment: () -> Void = {}
        var check: () -> Void = {}
        var dismissResult: () -> Void = {}
        var reload: () -> Void = {}
        var openTransactions: () -> Void = {}
    }

    let state: State
    let actions: Actions
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        List {
            Section {
                SimulatedNotice()
                if let balance = state.balance {
                    LabeledContent(L10n.string("store_balance")) {
                        Text(verbatim: countText(balance)).monospacedDigit()
                    }
                    .accessibilityIdentifier("store_balance")
                }
            }
            if let result = state.result {
                Section { resultRows(result) }
            }
            if state.pending != nil {
                Section { pendingRows }
            }
            if let failure = state.failure {
                Section {
                    Label(L10n.string("store_purchase_failed"), systemImage: "exclamationmark.circle")
                        .font(.headline)
                    Text(verbatim: failure.error.message).foregroundStyle(.secondary)
                    Button(L10n.string("ui_retry"), action: actions.retryPurchase)
                        .disabled(!state.canPurchase)
                        .accessibilityIdentifier("store_retry")
                }
            }
            Section(L10n.string("store_packs")) { packRows }
            Section {
                Button(action: actions.openTransactions) {
                    HStack {
                        Label(L10n.string("transactions_title"), systemImage: "list.bullet.rectangle")
                        Spacer()
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                    }
                    .contentShape(Rectangle())
                }
                .foregroundStyle(.primary)
                .accessibilityIdentifier("store_transactions")
            }
        }
        .listStyle(.insetGrouped)
        .frame(maxWidth: 700)
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder private var packRows: some View {
        if state.phase == .loading {
            ProgressView().frame(maxWidth: .infinity)
        } else if case .failed(let error) = state.phase {
            Text(verbatim: error.message).foregroundStyle(.secondary)
            Button(L10n.string("ui_retry"), action: actions.reload)
        } else if state.packs.isEmpty {
            Text(L10n.string("store_empty")).foregroundStyle(.secondary)
        } else {
            ForEach(state.packs) { pack in
                Button {
                    actions.purchase(pack)
                } label: {
                    packLabel(pack).contentShape(Rectangle())
                }
                .foregroundStyle(.primary)
                .disabled(!state.canPurchase)
                .accessibilityIdentifier("store_pack_\(pack.id)")
            }
        }
    }

    private func packLabel(_ pack: CreditPack) -> some View {
        // Chữ cỡ accessibility: xếp dọc.
        let layout =
            typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            Label(L10n.string("store_credits", countText(pack.credits)), systemImage: "bitcoinsign.circle")
                .font(.headline)
            if !typeSize.isAccessibilitySize { Spacer() }
            if state.buyingProductId == pack.id {
                ProgressView()
            } else {
                Text(verbatim: priceText(pack.priceVnd)).monospacedDigit().foregroundStyle(PokeColor.primary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private func resultRows(_ payment: Payment) -> some View {
        switch payment.status {
        case .succeeded:
            Label(L10n.string("store_succeeded"), systemImage: "checkmark.circle.fill").font(.headline)
            if let balance = payment.creditBalance {
                Text(L10n.string("store_new_balance", countText(balance)))
            }
        case .canceled:
            Label(L10n.string("store_canceled"), systemImage: "xmark.circle").font(.headline)
        default:
            Label(L10n.string("store_expired"), systemImage: "clock.badge.xmark").font(.headline)
        }
        if payment.status != .succeeded, let failure = payment.lastFailure {
            Text(verbatim: paymentFailureText(failure)).foregroundStyle(.secondary)
        }
        Button(L10n.string("designsystem_ok"), action: actions.dismissResult)
            .accessibilityIdentifier("store_dismiss_result")
    }

    @ViewBuilder private var pendingRows: some View {
        if state.latest?.status == .processing {
            Label(L10n.string("store_processing"), systemImage: "hourglass").font(.headline)
            Text(L10n.string("store_processing_message")).foregroundStyle(.secondary)
        } else if state.latest == nil && !state.checkFailed {
            Label(L10n.string("store_checking"), systemImage: "arrow.clockwise").font(.headline)
        } else {
            Label(L10n.string("store_unfinished"), systemImage: "creditcard").font(.headline)
            if let failure = state.latest?.lastFailure {
                Text(verbatim: paymentFailureText(failure)).foregroundStyle(.secondary)
            }
        }
        if state.checkFailed {
            Text(L10n.string("store_check_failed")).foregroundStyle(.secondary)
        }
        if state.latest?.status != .processing {
            Button(L10n.string("store_continue"), action: actions.continuePayment)
                .accessibilityIdentifier("store_continue")
        }
        Button(action: actions.check) {
            HStack {
                Text(L10n.string("store_check_again"))
                if state.isChecking {
                    Spacer()
                    ProgressView()
                }
            }
        }
        .disabled(state.isChecking)
        .accessibilityIdentifier("store_check_again")
    }
}
