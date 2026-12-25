import SwiftData

/// Giá trị lẻ (vd. tổng số Pokémon).
@Model
final class CacheValue {
    @Attribute(.unique) var key: String
    var number: Int
    init(key: String, number: Int) { self.key = key; self.number = number }
}
