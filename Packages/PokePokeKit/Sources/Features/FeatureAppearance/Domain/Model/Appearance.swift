import Foundation

/// `GET v1/me/appearance` (docs backend).
public struct Appearance: Equatable, Sendable, Codable {
    /// Đã lưu. Chỉ dùng khi gửi lên server.
    public let selected: AppearanceSelection
    /// Đang được hưởng. **App vẽ theo đây.**
    public let effective: AppearanceSelection
    /// Ảnh nhỏ của avatar; nil khi không chọn.
    public let avatarImageURL: URL?
    public let frames: [AppearanceOption]
    public let themes: [AppearanceOption]
    public let icons: [AppearanceOption]

    public init(
        selected: AppearanceSelection, effective: AppearanceSelection, avatarImageURL: URL? = nil,
        frames: [AppearanceOption] = [], themes: [AppearanceOption] = [], icons: [AppearanceOption] = []
    ) {
        self.selected = selected; self.effective = effective; self.avatarImageURL = avatarImageURL
        self.frames = frames; self.themes = themes; self.icons = icons
    }
}
