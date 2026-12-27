import Types

// Protocol của tầng Data (một file một protocol, theo feature). Cài đặt ở PokemonData, fake ở TestSupport.
// Mọi lỗi là AppError (typed throws). Luật offline nằm trong repository (offline-first).

public protocol PokemonRepository: Sendable {
    /// GET v1/pokemon?offset&limit=pokemonPageSize → lưu cache → trả trang.
    /// Mất mạng: trả trang từ cache (vị trí liên tục từ offset, `isOffline = true`); cache không có → throw `.noConnection`.
    func page(offset: Int) async throws(AppError) -> PokemonPage
    /// GET v1/pokemon/search?q&limit. 400 `invalid_parameter` → `.notFound`.
    /// Mất mạng: tìm trong cache (tên chứa query, hoặc query là số = id); rỗng → `.notFound`.
    func search(_ query: String) async throws(AppError) -> SearchOutcome
    /// GET v1/pokemon/{id} → lưu cache. Mất mạng: cache (`isOffline = true`), không có → throw `.noConnection`.
    func detail(id: Int) async throws(AppError) -> Snapshot<PokemonDetail>
}
