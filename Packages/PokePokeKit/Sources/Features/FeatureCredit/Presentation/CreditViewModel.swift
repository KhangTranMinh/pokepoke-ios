import AuthDomain
import CreditDomain
import FlagDomain
import Observation
import Types

/// Trang Credit: số dư và lịch sử phân trang theo cursor (api.md §14). Phần nạp có ViewModel riêng.
@MainActor @Observable
public final class CreditViewModel {
    public enum Phase: Equatable {
        case loading
        case loaded
        case failed(AppError)
    }

    public private(set) var phase: Phase = .loading
    public private(set) var items: [CreditEntry] = []
    public private(set) var nextCursor: String?
    public private(set) var loadMoreError: AppError?
    /// Lỗi khi kéo làm mới lúc đã có danh sách.
    public var error: AppError?

    public var isLoadingMore: Bool { pageRequest != nil }

    @ObservationIgnored private let repository: any CreditRepository
    private let credit: CreditStore
    private let featureFlags: FeatureFlagsStore
    @ObservationIgnored private let session: SessionStore
    /// Màn thuộc về user này; đổi user thì mọi kết quả tới sau bị bỏ.
    @ObservationIgnored private let owner: String?
    @ObservationIgnored private var reloadCount = 0
    @ObservationIgnored private var pageCount = 0
    /// Trang đang tải; nil = không tải. Danh sách được thay mới → nil, kết quả trang cũ bị bỏ.
    private var pageRequest: Int?

    public init(
        repository: any CreditRepository, credit: CreditStore, featureFlags: FeatureFlagsStore, session: SessionStore
    ) {
        self.repository = repository
        self.credit = credit
        self.featureFlags = featureFlags
        self.session = session
        owner = session.session?.userId
    }

    private var isOwnerCurrent: Bool { session.session?.userId == owner }

    /// Cờ `credit_balance` che cả số dư và lịch sử.
    public var showsBalance: Bool { featureFlags.isEnabled(.creditBalance) }
    public var balance: Int? { credit.balance }
    public var isBalanceStale: Bool { credit.isStale }

    /// `.task`, `.refreshable`: số dư và trang đầu của lịch sử.
    public func start() async {
        guard showsBalance else { return }
        async let balance: Void = credit.refresh()
        await load()
        await balance
    }

    /// Retry, sau khi nạp xong: tải trang đầu.
    public func load() async {
        reloadCount += 1
        let current = reloadCount
        do throws(AppError) {
            let page = try await repository.entries(cursor: nil)
            guard current == reloadCount, isOwnerCurrent else { return }
            items = Self.appending(page.items, to: [])
            nextCursor = page.nextCursor
            pageRequest = nil
            loadMoreError = nil
            phase = .loaded
        } catch .cancelled {
        } catch {
            guard current == reloadCount, isOwnerCurrent else { return }
            if phase == .loaded { self.error = error } else { phase = .failed(error) }
        }
    }

    /// Cuộn tới cuối. Đang tải hoặc đang lỗi (chờ Retry) thì bỏ qua.
    public func loadMore() async {
        guard pageRequest == nil, loadMoreError == nil, let cursor = nextCursor else { return }
        pageCount += 1
        let current = pageCount
        pageRequest = current
        do throws(AppError) {
            let page = try await repository.entries(cursor: cursor)
            guard current == pageRequest, isOwnerCurrent else { return }
            items = Self.appending(page.items, to: items)
            nextCursor = page.nextCursor
            pageRequest = nil
        } catch .cancelled {
            if current == pageRequest { pageRequest = nil }
        } catch {
            guard current == pageRequest, isOwnerCurrent else { return }
            pageRequest = nil
            loadMoreError = error
        }
    }

    public func retryLoadMore() async {
        loadMoreError = nil
        await loadMore()
    }

    /// Nối trang mới, bỏ dòng trùng id.
    static func appending(_ page: [CreditEntry], to items: [CreditEntry]) -> [CreditEntry] {
        var seen = Set(items.map(\.id))
        return items + page.filter { seen.insert($0.id).inserted }
    }
}
