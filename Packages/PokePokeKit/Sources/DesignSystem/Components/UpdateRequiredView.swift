import Localization
import SwiftUI

/// Màn chặn toàn app khi bản đang chạy quá cũ. Không có `updateURL` → chỉ hiện thông báo.
public struct UpdateRequiredView: View {
    let updateURL: URL?
    @Environment(\.openURL) private var openURL

    public init(updateURL: URL?) { self.updateURL = updateURL }

    public var body: some View {
        ContentUnavailableView {
            Label(L10n.string("ui_update_required_title"), systemImage: "arrow.down.app")
                .accessibilityIdentifier("update_required")
        } description: {
            Text(L10n.string("ui_update_required_message"))
        } actions: {
            if let updateURL {
                Button(L10n.string("ui_update_button")) { openURL(updateURL) }
                    .pokeProminentButton()
                    .accessibilityIdentifier("update_required_button")
            }
        }
    }
}

#Preview("UpdateRequired") { UpdateRequiredView(updateURL: URL(string: "https://example.com")) }
#Preview("UpdateRequired dark, no URL") { UpdateRequiredView(updateURL: nil).preferredColorScheme(.dark) }
