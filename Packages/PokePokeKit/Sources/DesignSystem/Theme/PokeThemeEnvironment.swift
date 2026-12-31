import SwiftUI

extension EnvironmentValues {
    /// Bộ màu đang dùng; RootView đặt theo `effective.themeId` (docs backend).
    @Entry public var pokeTheme: PokeTheme = .standard
}
