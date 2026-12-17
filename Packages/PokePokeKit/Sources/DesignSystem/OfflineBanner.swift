import Localization
import SwiftUI

/// Dải báo đang hiện dữ liệu cache vì mất mạng.
public struct OfflineBanner: View {
    public init() {}
    public var body: some View {
        Label(L10n.string("ui_offline_banner"), systemImage: "wifi.slash")
            .font(.footnote)
            .frame(maxWidth: .infinity)
            .padding(8)
            .background(.yellow.opacity(0.25), in: RoundedRectangle(cornerRadius: 8))
            .accessibilityIdentifier("offline_banner")
    }
}

#Preview("OfflineBanner") { OfflineBanner().padding() }
#Preview("OfflineBanner dark") { OfflineBanner().padding().preferredColorScheme(.dark) }
