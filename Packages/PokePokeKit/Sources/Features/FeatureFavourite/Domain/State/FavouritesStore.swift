import Foundation
import Observation
import PokemonDomain
import Types

/// Danh sách favourite dùng chung cho tab Favourite, nút tim ở Details. SwiftUI quan sát trực tiếp.
@MainActor @Observable
public final class FavouritesStore {
    public enum SyncState: Equatable, Sendable { case idle, syncing, synced, failed(AppError) }

    public private(set) var items: [FavouritePokemon] = []
    public private(set) var syncState: SyncState = .idle

    @ObservationIgnored private let repository: any FavouritesRepository
    @ObservationIgnored private let now: @Sendable () -> Date
    @ObservationIgnored private var syncTask: Task<Void, Never>?
    @ObservationIgnored private var generation = 0  // tăng khi clear(): kết quả sync cũ bị bỏ

    public init(repository: any FavouritesRepository, now: @escaping @Sendable () -> Date = Date.init) {
        self.repository = repository
        self.now = now
    }

    public func isFavourite(_ pokemonId: Int) -> Bool { items.contains { $0.pokemon.id == pokemonId } }

    /// Nạp cache (lúc khởi động khi đã đăng nhập). Lỗi bỏ qua.
    public func loadCache() async {
        if let cached = try? await repository.cached() { items = cached }
    }

    /// Đồng bộ với server. Gọi chồng nhau → dùng chung một lần gọi.
    public func sync() async {
        if let syncTask { return await syncTask.value }
        let started = generation
        let task = Task {
            syncState = .syncing
            do throws(AppError) {
                let fresh = try await repository.fetch()
                guard started == generation else { return }
                items = fresh
                syncState = .synced
            } catch {
                guard started == generation else { return }
                syncState = .failed(error)
            }
        }
        syncTask = task
        await task.value
        syncTask = nil
    }

    /// Lạc quan: đổi `items` ngay → gọi server → lỗi thì hoàn tác (trừ 401: session bị xóa, list cũng bị xóa).
    /// Trả trạng thái mới (true = vừa thêm).
    @discardableResult
    public func toggle(_ pokemon: PokemonSummary) async throws(AppError) -> Bool {
        if isFavourite(pokemon.id) {
            try await remove(pokemonId: pokemon.id)
            return false
        }
        let item = FavouritePokemon(pokemon: pokemon, addedAt: now())
        items.insert(item, at: 0)
        do throws(AppError) {
            try await repository.add(pokemon, addedAt: item.addedAt)
        } catch {
            if !error.isUnauthorized { items.removeAll { $0.pokemon.id == pokemon.id } }
            throw error
        }
        return true
    }

    public func remove(pokemonId: Int) async throws(AppError) {
        guard let index = items.firstIndex(where: { $0.pokemon.id == pokemonId }) else { return }
        let removed = items.remove(at: index)
        do throws(AppError) {
            try await repository.remove(pokemonId: pokemonId)
        } catch {
            if !error.isUnauthorized, !isFavourite(pokemonId) { items.insert(removed, at: min(index, items.count)) }
            throw error
        }
    }

    /// Logout / 401.
    public func clear() async {
        generation += 1
        items = []
        syncState = .idle
        await repository.clearCache()
    }
}
