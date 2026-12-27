import AppearanceDomain

/// Bản lưu trên máy, kèm chủ của nó.
struct SavedAppearance: Codable {
    let userId: String
    let appearance: Appearance
}
