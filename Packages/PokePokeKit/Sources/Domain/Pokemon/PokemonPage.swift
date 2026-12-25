import Foundation

public let pokemonPageSize = 20

/// Một trang của list (vị trí offset ..< offset + items.count).
public struct PokemonPage: Equatable, Sendable {
    public let items: [PokemonSummary]
    public let isOffline: Bool  // trang lấy từ cache vì mất mạng
    public let endReached: Bool  // không còn trang sau
    public init(items: [PokemonSummary], isOffline: Bool, endReached: Bool) {
        self.items = items; self.isOffline = isOffline; self.endReached = endReached
    }
}
