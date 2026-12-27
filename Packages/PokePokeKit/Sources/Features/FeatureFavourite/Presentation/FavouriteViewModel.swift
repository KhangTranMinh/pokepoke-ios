import AuthDomain
import FavouriteDomain
import Navigation
import Observation
import PokemonDomain
import Types

@MainActor @Observable
public final class FavouriteViewModel {
    public enum Content: Equatable {
        case loggedOut, loading, empty
        case items([PokemonSummary])
        case failed(AppError)
    }

    /// Xóa favourite thất bại → alert (item đã được store hoàn lại).
    public var error: AppError?

    @ObservationIgnored private let session: SessionStore
    @ObservationIgnored private let favourites: FavouritesStore
    @ObservationIgnored private let router: Router

    public init(session: SessionStore, favourites: FavouritesStore, router: Router) {
        self.session = session
        self.favourites = favourites
        self.router = router
    }

    /// Tính từ session + store (không lưu): SwiftUI theo dõi trực tiếp hai store.
    public var content: Content {
        guard session.isLoggedIn else { return .loggedOut }
        if !favourites.items.isEmpty { return .items(favourites.items.map(\.pokemon)) }
        switch favourites.syncState {
        case .idle, .syncing: return .loading
        case .failed(let error): return .failed(error)
        case .synced: return .empty
        }
    }

    /// Sync lỗi mạng nhưng vẫn có item (cache) → báo đang xem dữ liệu cũ.
    public var isOffline: Bool {
        favourites.syncState == .failed(.noConnection) && !favourites.items.isEmpty
    }

    /// `.refreshable` và nút Retry. Không tự sync khi mở tab: `SessionStore` đã sync.
    public func refresh() async { await favourites.sync() }

    public func remove(_ pokemon: PokemonSummary) async {
        do throws(AppError) {
            try await favourites.remove(pokemonId: pokemon.id)
        } catch .cancelled {
        } catch {
            self.error = error
        }
    }

    public func login() { router.presentLogin() }

    public func open(_ pokemon: PokemonSummary) {
        router.show(.details(pokemonId: pokemon.id), in: .favourite)
    }
}
