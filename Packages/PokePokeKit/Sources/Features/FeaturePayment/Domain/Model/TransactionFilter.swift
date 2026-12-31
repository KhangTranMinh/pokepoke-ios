/// Một phần của lịch sử thanh toán (`type`, docs backend). Hoàn tiền nằm ở phần của thứ được hoàn.
public enum TransactionFilter: String, CaseIterable, Sendable {
    case topup, subscription
}
