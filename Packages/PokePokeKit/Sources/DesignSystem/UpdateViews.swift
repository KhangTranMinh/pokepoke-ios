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

/// Dải "Có bản mới", đóng được. Không có `updateURL` → không có nút cập nhật.
public struct UpdateAvailableBanner: View {
    let updateURL: URL?
    let dismiss: () -> Void
    @Environment(\.openURL) private var openURL

    public init(updateURL: URL?, dismiss: @escaping () -> Void) {
        self.updateURL = updateURL
        self.dismiss = dismiss
    }

    public var body: some View {
        HStack(spacing: 12) {
            Label(L10n.string("ui_update_available"), systemImage: "arrow.down.circle")
                .accessibilityIdentifier("update_banner")
            Spacer()
            if let updateURL {
                Button(L10n.string("ui_update_button")) { openURL(updateURL) }
                    .bold()
            }
            Button(action: dismiss) {
                Image(systemName: "xmark")
                    .frame(minWidth: 32, minHeight: 32)
            }
            .accessibilityLabel(L10n.string("ui_update_dismiss"))
            .accessibilityIdentifier("update_banner_dismiss")
        }
        .font(.footnote)
        .padding(.horizontal)
        .padding(.vertical, 4)
        .background(PokeColor.surfaceContainer)
    }
}

#Preview("UpdateRequired") { UpdateRequiredView(updateURL: URL(string: "https://example.com")) }
#Preview("UpdateRequired dark, no URL") { UpdateRequiredView(updateURL: nil).preferredColorScheme(.dark) }
#Preview("UpdateBanner") { UpdateAvailableBanner(updateURL: URL(string: "https://example.com")) {} }
#Preview("UpdateBanner dark") { UpdateAvailableBanner(updateURL: nil) {}.preferredColorScheme(.dark) }
