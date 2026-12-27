import SwiftUI

extension EnvironmentValues {
    /// Bộ màu đang dùng; RootView đặt theo `effective.themeId` (api.md §20).
    @Entry public var pokeTheme: PokeTheme = .standard
}
