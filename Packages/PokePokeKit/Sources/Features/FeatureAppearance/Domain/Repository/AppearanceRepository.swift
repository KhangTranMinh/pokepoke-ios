import Types

/// Avatar, khung, giao diện, icon của user đang đăng nhập (docs backend).
public protocol AppearanceRepository: Sendable {
    /// GET v1/me/appearance.
    func appearance() async throws(AppError) -> Appearance
    /// PUT v1/me/appearance, gửi đủ bốn field.
    func update(_ selection: AppearanceSelection) async throws(AppError) -> AppearanceUpdateOutcome
    /// Bản gần nhất của user này; user khác → nil.
    func savedAppearance(userId: String) -> Appearance?
    func saveAppearance(_ appearance: Appearance, userId: String)
    func clearSavedAppearance()
}
