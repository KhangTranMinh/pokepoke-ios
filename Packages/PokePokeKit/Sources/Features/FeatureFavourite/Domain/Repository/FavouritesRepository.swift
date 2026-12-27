import Foundation
import PokemonDomain
import Types

/// Favourite: server là nguồn chuẩn, SwiftData là cache. Logic lạc quan / hoàn tác nằm ở FavouritesStore.
public protocol FavouritesRepository: Sendable {
    /// Cache, mới thêm trước.
    func cached() async throws(AppError) -> [FavouritePokemon]
    /// GET v1/me/favourites → thay cả cache → trả list mới.
    func fetch() async throws(AppError) -> [FavouritePokemon]
    /// PUT v1/me/favourites/{id} rồi ghi cache.
    func add(_ pokemon: PokemonSummary, addedAt: Date) async throws(AppError)
    /// DELETE v1/me/favourites/{id} rồi xóa khỏi cache.
    func remove(pokemonId: Int) async throws(AppError)
    /// Chỉ xóa cache (logout / 401).
    func clearCache() async
}
