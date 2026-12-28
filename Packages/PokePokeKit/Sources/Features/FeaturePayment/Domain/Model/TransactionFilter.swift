/// Một phần của lịch sử thanh toán (`type`, api.md §19.4). Hoàn tiền nằm ở phần của thứ được hoàn.
public enum TransactionFilter: String, CaseIterable, Sendable {
    case topup, subscription
}
