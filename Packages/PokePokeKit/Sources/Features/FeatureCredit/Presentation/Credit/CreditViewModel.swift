import CreditDomain
import FlagDomain
import Observation

/// Trang Credit: số dư (docs backend). Phần nạp và trang lịch sử có ViewModel riêng.
@MainActor @Observable
public final class CreditViewModel {
    private let credit: CreditStore
    private let featureFlags: FeatureFlagsStore

    public init(credit: CreditStore, featureFlags: FeatureFlagsStore) {
        self.credit = credit
        self.featureFlags = featureFlags
    }

    /// Cờ `credit_balance` che số dư và lối vào lịch sử.
    public var showsBalance: Bool { featureFlags.isEnabled(.creditBalance) }
    public var balance: Int? { credit.balance }
    public var isBalanceStale: Bool { credit.isStale }

    /// `.task`, `.refreshable`.
    public func start() async {
        guard showsBalance else { return }
        await credit.refresh()
    }
}
