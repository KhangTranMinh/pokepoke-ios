import CreditDomain
import SwiftUI
import Types

/// Không biết ViewModel → preview được.
struct CreditContent<TopUp: View>: View {
    struct State {
        var showsBalance = true
        var balance: Int?
        var isStale = false
        var phase: CreditViewModel.Phase = .loaded
        var items: [CreditEntry] = []
        var nextCursor: String?
        var loadMoreError: AppError?
    }

    struct Actions {
        var reloadHistory: () -> Void = {}
        var loadMore: () -> Void = {}
        var retryLoadMore: () -> Void = {}
    }

    let state: State
    let actions: Actions
    @ViewBuilder let topUp: TopUp

    var body: some View {
        List {
            if state.showsBalance {
                Section { BalanceCard(balance: state.balance, isStale: state.isStale) }
            }
            topUp
            if state.showsBalance {
                CreditHistorySection(
                    phase: state.phase, items: state.items, nextCursor: state.nextCursor,
                    loadMoreError: state.loadMoreError, reload: actions.reloadHistory, loadMore: actions.loadMore,
                    retryLoadMore: actions.retryLoadMore)
            }
        }
        .listStyle(.insetGrouped)
        .frame(maxWidth: 700)
        .frame(maxWidth: .infinity)
    }
}
