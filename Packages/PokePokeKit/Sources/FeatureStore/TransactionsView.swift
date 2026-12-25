import Core
import DesignSystem
import Domain
import Localization
import SwiftUI

public struct TransactionsView: View {
    @Bindable var viewModel: TransactionsViewModel

    public init(viewModel: TransactionsViewModel) { self.viewModel = viewModel }

    public var body: some View {
        content
            .navigationTitle(L10n.string("transactions_title"))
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
                    VStack {
                        ContentUnavailableView(
                            L10n.string("transactions_empty"), systemImage: "list.bullet.rectangle")
                        SimulatedNotice()
                    }
                    .padding()
                    .containerRelativeFrame(.vertical)
                }
                .refreshable { await viewModel.load() }
            } else {
                TransactionList(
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

struct TransactionList: View {
    let items: [StoreTransaction]
    let nextCursor: String?
    let loadMoreError: AppError?
    let loadMore: () -> Void
    let retry: () -> Void

    var body: some View {
        List {
            SimulatedNotice()
            ForEach(items) { TransactionRow(item: $0) }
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

struct TransactionRow: View {
    let item: StoreTransaction
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let stacked = typeSize.isAccessibilitySize
        let layout =
            stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))
        layout {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: transactionKindText(item.kind)).font(.headline)
                if let product = transactionProductText(item) { Text(verbatim: product) }
                if item.status == .failed {
                    Label(failedText, systemImage: "exclamationmark.circle")
                        .font(.footnote).foregroundStyle(.red)
                }
                if let start = item.periodStart, let end = item.periodEnd {
                    Text(verbatim: "\(dateTimeText(start)) – \(dateTimeText(end))")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Text(verbatim: footnote).font(.footnote).foregroundStyle(.secondary)
            }
            if !stacked { Spacer() }
            VStack(alignment: stacked ? .leading : .trailing, spacing: 2) {
                Text(verbatim: priceText(item.amountVnd))
                    .font(.headline.monospacedDigit())
                    .foregroundStyle(item.status == .failed ? Color.secondary : Color.primary)
                if let change = item.creditChange {
                    Text(L10n.string("store_credits", signedText(change)))
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(change > 0 ? Color.green : Color.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("transaction_\(item.id)")
    }

    private var failedText: String {
        let failed = L10n.string("transactions_failed")
        return item.failure.map { "\(failed): \(paymentFailureText($0))" } ?? failed
    }

    private var footnote: String {
        let date = dateTimeText(item.createdAt)
        return item.cardLast4.map { "\(date) · •••• \($0)" } ?? date
    }
}
