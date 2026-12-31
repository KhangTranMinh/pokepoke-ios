/// Bốn lựa chọn của user (docs backend); nil = mặc định. Id là chuỗi của server, kể cả id app chưa có:
/// giữ nguyên để khi lưu mục khác không làm mất.
public struct AppearanceSelection: Equatable, Sendable, Codable {
    public var avatarPokemonId: Int?
    public var frameId: String?
    public var themeId: String?
    /// Icon app (I34).
    public var iconId: String?

    public init(avatarPokemonId: Int? = nil, frameId: String? = nil, themeId: String? = nil, iconId: String? = nil) {
        self.avatarPokemonId = avatarPokemonId; self.frameId = frameId; self.themeId = themeId; self.iconId = iconId
    }
}
