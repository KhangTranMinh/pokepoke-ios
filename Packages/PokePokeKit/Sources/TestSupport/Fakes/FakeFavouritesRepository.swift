import FavouriteDomain
import Foundation
import PokemonDomain
import Types

// Fake repository cho test ViewModel / store. MainActor: test (@MainActor) đặt kết quả rồi gọi, không cần await.
// Method async của class MainActor thỏa được requirement async của protocol Sendable.

@MainActor
public final class FakeFavouritesRepository: FavouritesRepository {
    public var cachedItems: [FavouritePokemon] = []
    public var fetchResult: Result<[FavouritePokemon], AppError> = .success([])
    public var addError: AppError?
    /// `fetch` chờ cổng này (giữ sync "đang bay").
    public var fetchGate: Gate?
    public var removeError: AppError?
    public private(set) var fetchCount = 0
    public private(set) var added: [Int] = []
    public private(set) var removed: [Int] = []
    public private(set) var clearCount = 0

    public nonisolated init() {}

    public func cached() async throws(AppError) -> [FavouritePokemon] { cachedItems }

    public func fetch() async throws(AppError) -> [FavouritePokemon] {
        fetchCount += 1
        await Task.yield()  // để test thấy được trạng thái "đang sync"
        await fetchGate?.wait()
        return try fetchResult.get()
    }

    public func add(_ pokemon: PokemonSummary, addedAt: Date) async throws(AppError) {
        added.append(pokemon.id)
        if let addError { throw addError }
    }

    public func remove(pokemonId: Int) async throws(AppError) {
        removed.append(pokemonId)
        if let removeError { throw removeError }
    }

    public func clearCache() async { clearCount += 1 }
}
