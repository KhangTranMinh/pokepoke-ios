import Core
import Domain
import Navigation
import Observation

@MainActor @Observable
public final class HomeViewModel {
    public enum Phase: Equatable { case loading, loaded, failed(AppError) }
    public enum SearchState: Equatable {
        case idle                                          // không tìm: hiện list
        case searching
        case results([PokemonSummary], isOffline: Bool)
        case notFound(query: String)
        case failed(AppError)
    }

    public private(set) var items: [PokemonSummary] = []
    public private(set) var phase: Phase = .loading
    public private(set) var isOffline = false
    public private(set) var isLoadingMore = false
    public private(set) var loadMoreError: AppError?
    public private(set) var endReached = false
    public private(set) var search: SearchState = .idle
    /// Bind với `.searchable`. Xóa hết chữ → quay lại list.
    public var query = "" {
        didSet { if query.trimmingCharacters(in: .whitespaces).isEmpty { search = .idle } }
    }
    /// Lỗi một lần (làm mới thất bại) → `.errorAlert`.
    public var error: AppError?

    @ObservationIgnored private let repository: any PokemonRepository
    @ObservationIgnored private let router: Router

    public init(repository: any PokemonRepository, router: Router) {
        self.repository = repository
        self.router = router
    }

    /// `.task` của view: chỉ tải lần đầu (quay lại tab không tải lại).
    public func loadIfNeeded() async {
        guard phase != .loaded, items.isEmpty else { return }
        await reload()
    }

    /// Tải lại từ đầu (lần đầu, nút Retry khi lỗi).
    public func reload() async {
        phase = .loading
        do throws(AppError) {
            apply(try await repository.page(offset: 0), replacing: true)
            phase = .loaded
        } catch .cancelled {
            // rời màn khi đang tải: lần sau .task gọi lại
        } catch {
            phase = .failed(error)
        }
    }

    /// Kéo để làm mới: lỗi → alert, list giữ nguyên.
    public func refresh() async {
        do throws(AppError) {
            apply(try await repository.page(offset: 0), replacing: true)
            phase = .loaded
        } catch .cancelled {
        } catch {
            self.error = error
        }
    }

    /// Gọi khi một card hiện ra (`.onAppear`): gần cuối list (6 item cuối) → tải trang sau.
    public func itemAppeared(_ item: PokemonSummary) async {
        guard phase == .loaded, !isLoadingMore, !endReached, loadMoreError == nil,
              let index = items.firstIndex(where: { $0.id == item.id }), index >= items.count - 6 else { return }
        await loadNextPage()
    }

    public func retryLoadMore() async {
        loadMoreError = nil
        await loadNextPage()
    }

    public func submitSearch() async {
        let text = query.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { search = .idle; return }
        search = .searching
        do throws(AppError) {
            switch try await repository.search(text) {
            case .found(let results, let offline): search = .results(results, isOffline: offline)
            case .notFound: search = .notFound(query: text)
            }
        } catch .cancelled {
            search = .idle
        } catch {
            search = .failed(error)
        }
    }

    public func open(_ pokemon: PokemonSummary) {
        router.show(.details(pokemonId: pokemon.id), in: .home)
    }

    private func loadNextPage() async {
        isLoadingMore = true
        defer { isLoadingMore = false }
        do throws(AppError) {
            apply(try await repository.page(offset: items.count), replacing: false)
        } catch .cancelled {
        } catch {
            loadMoreError = error
        }
    }

    private func apply(_ page: PokemonPage, replacing: Bool) {
        if replacing {
            items = page.items
        } else {
            let known = Set(items.map(\.id))
            items += page.items.filter { !known.contains($0.id) }
        }
        isOffline = page.isOffline
        endReached = page.endReached
    }
}
