import Localization
import SwiftUI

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

#Preview("UpdateBanner") { UpdateAvailableBanner(updateURL: URL(string: "https://example.com")) {} }
#Preview("UpdateBanner dark") { UpdateAvailableBanner(updateURL: nil) {}.preferredColorScheme(.dark) }
