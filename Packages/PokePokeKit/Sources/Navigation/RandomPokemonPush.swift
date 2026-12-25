/// Payload notification Pokémon ngẫu nhiên (api.md §10.3, các field ngoài "aps").
public enum RandomPokemonPush {
    /// type phải là "random_pokemon", pokemonId là chuỗi số nguyên dương; còn lại → nil (bỏ qua).
    /// Nhận `[String: String]` đã lọc từ userInfo (AppDelegate lọc trước để giá trị Sendable).
    public static func pokemonId(from fields: [String: String]) -> Int? {
        guard fields["type"] == "random_pokemon", let id = fields["pokemonId"].flatMap(Int.init), id > 0 else { return nil }
        return id
    }
}
