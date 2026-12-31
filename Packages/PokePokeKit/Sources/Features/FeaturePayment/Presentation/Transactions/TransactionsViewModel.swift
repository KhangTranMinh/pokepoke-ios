import AuthDomain
import Observation
import PaymentDomain
import Types

/// Một phần của lịch sử giao dịch (`filter`), phân trang theo cursor (docs backend).
@MainActor @Observable
public final class TransactionsViewModel {
    public enum Phase: Equatable {
        case loading
        case loaded
        case failed(AppError)
    }

    public private(set) var phase: Phase = .loading
    public private(set) var items: [PaymentTransaction] = []
    public private(set) var nextCursor: String?
    public private(set) var loadMoreError: AppError?
    /// Lỗi khi kéo làm mới lúc đã có danh sách.
    public var error: AppError?

    public var isLoadingMore: Bool { pageRequest != nil }

    public let filter: TransactionFilter

    @ObservationIgnored private let repository: any PaymentRepository
    @ObservationIgnored private let session: SessionStore
    /// Màn thuộc về user này; đổi user thì mọi kết quả tới sau bị bỏ.
    @ObservationIgnored private let owner: String?
    @ObservationIgnored private var reloadCount = 0
    @ObservationIgnored private var pageCount = 0
    /// Trang đang tải; nil = không tải. Danh sách được thay mới → nil, kết quả trang cũ bị bỏ.
    private var pageRequest: Int?

    public init(filter: TransactionFilter, repository: any PaymentRepository, session: SessionStore) {
        self.filter = filter
        self.repository = repository
        self.session = session
        owner = session.session?.userId
    }

    private var isOwnerCurrent: Bool { session.session?.userId == owner }

    /// `.task` của phần đang chọn: lần đầu được xem mới tải.
    public func loadIfNeeded() async {
        guard phase == .loading else { return }
        await load()
    }

    /// Retry, `.refreshable`: tải trang đầu.
    public func load() async {
        reloadCount += 1
        let current = reloadCount
        do throws(AppError) {
            let page = try await repository.transactions(type: filter, cursor: nil)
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
            let page = try await repository.transactions(type: filter, cursor: cursor)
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
    static func appending(_ page: [PaymentTransaction], to items: [PaymentTransaction]) -> [PaymentTransaction] {
        var seen = Set(items.map(\.id))
        return items + page.filter { seen.insert($0.id).inserted }
    }
}
