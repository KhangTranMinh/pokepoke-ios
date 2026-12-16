// Packages/PokePokeKit/Sources/AppShell/RootView.swift — màn tạm của I01
import SwiftUI
import Core
import Localization

/// I01: màn hình tạm, hiện môi trường đang chạy. I06 thay bằng TabView + Router.
public struct RootView: View {
    private let config: AppConfig
    public init(config: AppConfig) { self.config = config }
    public var body: some View {
        VStack(spacing: 8) {
            Text(verbatim: config.envName).accessibilityIdentifier("env_name")
            Text(verbatim: config.baseURL.absoluteString).accessibilityIdentifier("base_url")
        }
    }
}
