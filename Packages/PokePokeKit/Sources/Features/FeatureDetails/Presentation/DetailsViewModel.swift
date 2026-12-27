import FavouriteDomain
import Localization
import Navigation
import Observation
import PokemonDomain
import Types

@MainActor @Observable
public final class DetailsViewModel {
    public enum Phase: Equatable { case loading, loaded(PokemonDetail), failed(AppError) }

    public private(set) var phase: Phase = .loading
    public private(set) var isOffline = false
    public private(set) var isTogglingFavourite = false
    /// Toggle favourite thất bại → alert.
    public var error: AppError?
    /// "Đã thêm / bỏ yêu thích": view hiện 2 giây rồi đặt lại nil.
    public var toast: String?
    public let pokemonId: Int

    @ObservationIgnored private let repository: any PokemonRepository
    @ObservationIgnored private let favourites: FavouritesStore?
    @ObservationIgnored private let router: Router
    @ObservationIgnored private var isFetching = false

    public init(pokemonId: Int, repository: any PokemonRepository, favourites: FavouritesStore?, router: Router) {
        self.pokemonId = pokemonId
        self.repository = repository
        self.favourites = favourites
        self.router = router
    }

    public var isFavourite: Bool { favourites?.isFavourite(pokemonId) ?? false }
    public var showsFavouriteButton: Bool { favourites != nil }

    /// `.task` của view: chỉ khi đang `.loading` và chưa có lần tải nào chạy.
    public func loadIfNeeded() async {
        guard phase == .loading, !isFetching else { return }
        await fetch()
    }

    /// Nút Retry.
    public func reload() async {
        guard !isFetching else { return }
        phase = .loading
        await fetch()
    }

    public func toggleFavourite() async {
        guard let favourites, case .loaded(let detail) = phase, !isTogglingFavourite else { return }
        isTogglingFavourite = true
        defer { isTogglingFavourite = false }
        do throws(AppError) {
            let added = try await favourites.toggle(detail.summary)
            toast = L10n.string(added ? "details_added_favourite" : "details_removed_favourite")
        } catch .cancelled {
        } catch {
            self.error = error
        }
    }

    public func openEvolution(_ pokemonId: Int) {
        guard pokemonId != self.pokemonId else { return }
        router.push(.details(pokemonId: pokemonId))
    }

    private func fetch() async {
        isFetching = true
        defer { isFetching = false }
        do throws(AppError) {
            let snapshot = try await repository.detail(id: pokemonId)
            isOffline = snapshot.isOffline
            phase = .loaded(snapshot.value)
        } catch .cancelled {
            // rời màn khi đang tải: lần sau .task gọi lại
        } catch {
            phase = .failed(error)
        }
    }
}
