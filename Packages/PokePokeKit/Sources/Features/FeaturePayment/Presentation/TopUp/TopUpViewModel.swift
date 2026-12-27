import AuthDomain
import FlagDomain
import Observation
import PaymentDomain
import Types

/// Phần nạp của trang Credit (api.md §19). Giao dịch nằm ở `PaymentStore` để không mất khi rời trang.
@MainActor @Observable
public final class TopUpViewModel {
    public enum Phase: Equatable {
        case loading
        case loaded
        case failed(AppError)
    }

    public private(set) var phase: Phase = .loading
    public private(set) var packs: [CreditPack] = []

    @ObservationIgnored private let repository: any PaymentRepository
    public let payments: PaymentStore
    private let featureFlags: FeatureFlagsStore
    @ObservationIgnored private let session: SessionStore
    /// Màn thuộc về user này; đổi user thì mọi kết quả tới sau bị bỏ.
    @ObservationIgnored private let owner: String?
    @ObservationIgnored private var loadCount = 0

    public init(
        repository: any PaymentRepository, payments: PaymentStore, session: SessionStore,
        featureFlags: FeatureFlagsStore
    ) {
        self.repository = repository
        self.payments = payments
        self.session = session
        self.featureFlags = featureFlags
        owner = session.session?.userId
    }

    /// Cờ `topup` che danh sách gói.
    public var showsPacks: Bool { featureFlags.isEnabled(.topup) }
    /// Cả phần nạp: có gói để bán, hoặc còn thanh toán dở / kết quả chưa đóng.
    public var isShown: Bool {
        showsPacks || payments.pending != nil || payments.result != nil || payments.purchaseFailure != nil
    }
    public var succeededPaymentId: String? { payments.result?.status == .succeeded ? payments.result?.id : nil }

    /// Mở trang, kéo làm mới: giao dịch đang chờ và danh sách gói.
    public func start() async {
        async let pending: Void = payments.refresh()
        if showsPacks { await load() }
        await pending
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

    public func purchase(_ pack: CreditPack) async { await payments.purchase(productId: pack.id) }
}
