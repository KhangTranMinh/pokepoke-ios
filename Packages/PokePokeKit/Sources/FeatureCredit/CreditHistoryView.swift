import Core
import DesignSystem
import Domain
import Foundation
import Localization
import SwiftUI

public struct CreditHistoryView: View {
    @Bindable var viewModel: CreditHistoryViewModel

    let openTransactions: () -> Void

    public init(viewModel: CreditHistoryViewModel, openTransactions: @escaping () -> Void) {
        self.viewModel = viewModel
        self.openTransactions = openTransactions
    }

    public var body: some View {
        content
            .navigationTitle(L10n.string("credit_history_title"))
            // Lịch sử giao dịch đọc được cả khi cờ nạp tắt (api.md §13.4) nên có lối vào ở đây.
            .toolbar {
                Button(L10n.string("transactions_title"), systemImage: "creditcard", action: openTransactions)
                    .accessibilityIdentifier("credit_history_transactions")
            }
            .task { await viewModel.load() }
            .errorAlert($viewModel.error)
    }

    @ViewBuilder private var content: some View {
        switch viewModel.phase {
        case .loading:
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let error):
            ErrorView(error: error) { Task { await viewModel.load() } }
        case .loaded:
            if viewModel.items.isEmpty {
                ScrollView {
                    ContentUnavailableView(L10n.string("credit_history_empty"), systemImage: "list.bullet.rectangle")
                        .containerRelativeFrame(.vertical)
                }
                .refreshable { await viewModel.load() }
            } else {
                CreditHistoryList(
                    items: viewModel.items, nextCursor: viewModel.nextCursor,
                    loadMoreError: viewModel.loadMoreError,
                    loadMore: { Task { await viewModel.loadMore() } },
                    retry: { Task { await viewModel.retryLoadMore() } }
                )
                .refreshable { await viewModel.load() }
            }
        }
    }
}

func creditReasonText(_ reason: CreditReason) -> String { L10n.string("credit_reason_\(reason.rawValue)") }

/// "+50" / "-1".
func creditAmountText(_ amount: Int) -> String {
    amount.formatted(.number.sign(strategy: .always()).locale(Locale(identifier: L10n.language)))
}

struct CreditHistoryList: View {
    let items: [CreditEntry]
    let nextCursor: String?
    let loadMoreError: AppError?
    let loadMore: () -> Void
    let retry: () -> Void

    var body: some View {
        List {
            ForEach(items) { CreditEntryRow(entry: $0) }
            if loadMoreError != nil {
                LoadMoreFooter(isLoading: false, error: loadMoreError, retry: retry).frame(maxWidth: .infinity)
            } else if let nextCursor {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .id(nextCursor)  // trang mới → view mới, onAppear chạy lại nếu vẫn nhìn thấy
                    .onAppear(perform: loadMore)
            }
        }
        .frame(maxWidth: 700)
        .frame(maxWidth: .infinity)
    }
}

struct CreditEntryRow: View {
    let entry: CreditEntry

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: creditReasonText(entry.reason)).font(.headline)
                Text(
                    verbatim: entry.createdAt.formatted(
                        Date.FormatStyle(date: .abbreviated, time: .shortened)
                            .locale(Locale(identifier: L10n.language)))
                )
                .font(.footnote).foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(verbatim: creditAmountText(entry.amount))
                    .font(.headline.monospacedDigit())
                    .foregroundStyle(entry.amount > 0 ? Color.green : Color.primary)
                Text(L10n.string("credit_balance_after", entry.balanceAfter))
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("credit_entry_\(entry.id)")
    }
}

private let previewEntries = [
    CreditEntry(
        id: 42, amount: -1, balanceAfter: 69, reason: .chatQuestion, createdAt: Date(timeIntervalSince1970: 1_798_000_000)),
    CreditEntry(
        id: 17, amount: 20, balanceAfter: 20, reason: .welcome, createdAt: Date(timeIntervalSince1970: 1_797_000_000)),
]

#Preview("Credit history") {
    CreditHistoryList(
        items: previewEntries, nextCursor: nil, loadMoreError: nil, loadMore: {}, retry: {})
}
#Preview("Credit history error dark") {
    CreditHistoryList(
        items: previewEntries, nextCursor: "c", loadMoreError: .noConnection, loadMore: {}, retry: {}
    )
    .preferredColorScheme(.dark)
}
