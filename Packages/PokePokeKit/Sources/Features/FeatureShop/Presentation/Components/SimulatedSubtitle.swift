import Localization
import SwiftUI

/// Mọi màn thanh toán đều nói đây là mô phỏng, ngay dưới tiêu đề.
///
/// `navigationSubtitle` (iOS 26) chỉ có một dòng: chữ cỡ accessibility bị cắt cụt → dùng dòng ghim xuống được nhiều dòng,
/// như iOS cũ.
struct SimulatedSubtitle: ViewModifier {
    @Environment(\.dynamicTypeSize) private var typeSize

    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content
                .navigationSubtitle(Text(typeSize.isAccessibilitySize ? "" : L10n.string("shop_simulated")))
                .safeAreaInset(edge: .top, spacing: 0) {
                    if typeSize.isAccessibilitySize { header }
                }
        } else {
            content.safeAreaInset(edge: .top, spacing: 0) { header }
        }
    }

    private var header: some View {
        Text(L10n.string("shop_simulated"))
            .font(.footnote)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .padding(.horizontal)
            .padding(.vertical, 4)
            .background(Color(.systemGroupedBackground), ignoresSafeAreaEdges: [])  // không tràn lên tiêu đề
            .accessibilityIdentifier("shop_simulated")
    }
}
