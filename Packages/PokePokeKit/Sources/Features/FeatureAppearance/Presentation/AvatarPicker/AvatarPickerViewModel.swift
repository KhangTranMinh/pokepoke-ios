import Observation
import PokemonDomain
import Types

/// Chọn Pokémon làm avatar: danh sách phân trang và tìm, như màn Home (offline-first).
@MainActor @Observable
public final class AvatarPickerViewModel {
    public enum Phase: Equatable {
        case loading
        case loaded
        case failed(AppError)
    }

    public private(set) var phase: Phase = .loading
    public private(set) var items: [PokemonSummary] = []
    public private(set) var loadMoreError: AppError?
    public private(set) var endReached = false
    /// nil = không tìm; rỗng = không có kết quả.
    public private(set) var results: [PokemonSummary]?
    public var searchError: AppError?
    public var query = "" {
        didSet { if query.trimmingCharacters(in: .whitespaces).isEmpty { results = nil } }
    }

    public var shown: [PokemonSummary] { results ?? items }

    @ObservationIgnored private let repository: any PokemonRepository
    private var isLoadingMore = false

    public init(repository: any PokemonRepository) { self.repository = repository }

    public func load() async {
        guard items.isEmpty else { return }
        phase = .loading
        do throws(AppError) {
            let page = try await repository.page(offset: 0)
            items = page.items
            endReached = page.endReached
            phase = .loaded
        } catch .cancelled {
        } catch {
            phase = .failed(error)
        }
    }

    /// Ô gần cuối hiện ra → tải trang sau.
    public func itemAppeared(_ item: PokemonSummary) async {
        guard results == nil, loadMoreError == nil, item.id == items.last?.id else { return }
        await loadMore()
    }

    public func retryLoadMore() async {
        loadMoreError = nil
        await loadMore()
    }

    private func loadMore() async {
        guard !isLoadingMore, !endReached else { return }
        isLoadingMore = true
        defer { isLoadingMore = false }
        do throws(AppError) {
            let page = try await repository.page(offset: items.count)
            let known = Set(items.map(\.id))
            items += page.items.filter { !known.contains($0.id) }
            endReached = page.endReached
        } catch .cancelled {
        } catch {
            loadMoreError = error
        }
    }

    public func search() async {
        let text = query.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        do throws(AppError) {
            let outcome = try await repository.search(text)
            // Ô tìm đã đổi trong lúc chờ → bỏ.
            guard text == query.trimmingCharacters(in: .whitespaces) else { return }
            switch outcome {
            case .found(let found, _): results = found
            case .notFound: results = []
            }
        } catch .cancelled {
        } catch {
            searchError = error
        }
    }
}
