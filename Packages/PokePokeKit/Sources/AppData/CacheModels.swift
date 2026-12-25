import Domain
import Foundation
import SwiftData

// Bảng SwiftData. Chỉ dùng BÊN TRONG các @ModelActor của AppData — không bao giờ trả ra ngoài
// (PersistentModel không Sendable). Ra ngoài luôn là struct Domain.

@Model
final class CachedPokemon {
    @Attribute(.unique) var id: Int
    var name: String
    var imageURL: URL
    var thumbnailURL: URL
    /// Vị trí trong list (0, 1, 2...). -1 = chưa biết (chỉ thấy qua search / detail).
    var position: Int
    /// `PokemonDetailRecord` đã encode JSON; nil = chưa tải detail.
    var detailData: Data?

    init(_ summary: PokemonSummary, position: Int = -1) {
        id = summary.id
        name = summary.name
        imageURL = summary.imageURL
        thumbnailURL = summary.thumbnailURL
        self.position = position
    }

    func update(_ summary: PokemonSummary) {
        name = summary.name
        imageURL = summary.imageURL
        thumbnailURL = summary.thumbnailURL
    }

    var summary: PokemonSummary { PokemonSummary(id: id, name: name, imageURL: imageURL, thumbnailURL: thumbnailURL) }
}

@Model
final class CachedFavourite {
    @Attribute(.unique) var pokemonId: Int
    var name: String
    var imageURL: URL
    var thumbnailURL: URL
    var addedAt: Date

    init(_ favourite: FavouritePokemon) {
        pokemonId = favourite.pokemon.id
        name = favourite.pokemon.name
        imageURL = favourite.pokemon.imageURL
        thumbnailURL = favourite.pokemon.thumbnailURL
        addedAt = favourite.addedAt
    }

    var model: FavouritePokemon {
        FavouritePokemon(
            pokemon: PokemonSummary(id: pokemonId, name: name, imageURL: imageURL, thumbnailURL: thumbnailURL),
            addedAt: addedAt)
    }
}

/// Giá trị lẻ (vd. tổng số Pokémon).
@Model
final class CacheValue {
    @Attribute(.unique) var key: String
    var number: Int
    init(key: String, number: Int) { self.key = key; self.number = number }
}

public enum AppDatabase {
    static let schema = Schema([CachedPokemon.self, CachedFavourite.self, CacheValue.self, CachedEvent.self])

    /// App: file mặc định trong Application Support. Test: `inMemory: true`.
    /// Đổi schema khi chưa phát hành: lỗi mở store → xóa store rồi tạo lại (chỉ là cache).
    public static func makeContainer(inMemory: Bool = false) throws -> ModelContainer {
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory)
        do {
            return try ModelContainer(for: schema, configurations: configuration)
        } catch  where !inMemory {
            try? FileManager.default.removeItem(at: configuration.url)
            return try ModelContainer(for: schema, configurations: configuration)
        }
    }
}
