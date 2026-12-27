import AuthDomain
import CreditDomain
import FlagDomain
import Observation
import ShopDomain
import Types

/// Màn nạp credit (api.md §19). Giao dịch nằm ở `PaymentStore` để không mất khi rời màn.
@MainActor @Observable
public final class ShopViewModel {
    public enum Phase: Equatable {
        case loading
        case loaded
        case failed(AppError)
    }

    public private(set) var phase: Phase = .loading
    public private(set) var packs: [CreditPack] = []

    @ObservationIgnored private let repository: any ShopRepository
    public let payments: PaymentStore
    private let credit: CreditStore
    private let featureFlags: FeatureFlagsStore
    @ObservationIgnored private let session: SessionStore
    /// Màn thuộc về user này; đổi user thì mọi kết quả tới sau bị bỏ.
    @ObservationIgnored private let owner: String?
    @ObservationIgnored private var loadCount = 0

    public init(
        repository: any ShopRepository, payments: PaymentStore, session: SessionStore, credit: CreditStore,
        featureFlags: FeatureFlagsStore
    ) {
        self.repository = repository
        self.payments = payments
        self.session = session
        self.credit = credit
        self.featureFlags = featureFlags
        owner = session.session?.userId
    }

    /// Chỉ hiện số dư khi cờ credit bật (như tab Me).
    public var balance: Int? { featureFlags.isEnabled(.creditBalance) ? credit.balance : nil }

    /// `.task` của màn: số dư, giao dịch đang chờ, danh sách gói.
    public func start() async {
        async let balance: Void = refreshBalance()
        async let pending: Void = payments.refresh()
        await load()
        _ = await (balance, pending)
    }

    public func load() async {
        loadCount += 1
        let current = loadCount
        if phase != .loaded { phase = .loading }
        do throws(AppError) {
            let catalog = try await repository.catalog()
            guard current == loadCount, session.session?.userId == owner else { return }
            packs = catalog.creditPacks
            phase = .loaded
        } catch .cancelled {
        } catch {
            guard current == loadCount, session.session?.userId == owner else { return }
            if phase != .loaded { phase = .failed(error) }
        }
    }

    /// Hàng "Gói subscription".
    public var showsSubscription: Bool { featureFlags.isEnabled(.subscription) }

    private func refreshBalance() async {
        if featureFlags.isEnabled(.creditBalance) { await credit.refresh() }
    }

    public func purchase(_ pack: CreditPack) async { await payments.purchase(productId: pack.id) }
}
