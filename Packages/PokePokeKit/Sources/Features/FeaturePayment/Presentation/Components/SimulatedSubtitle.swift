import Localization
import SwiftUI

/// Mọi màn thanh toán đều nói đây là mô phỏng, ngay dưới tiêu đề.
///
/// `navigationSubtitle` (iOS 26) chỉ có một dòng: chữ cỡ accessibility bị cắt cụt → dùng dòng ghim xuống được nhiều dòng,
/// như iOS cũ.
public struct SimulatedSubtitle: ViewModifier {
    /// false = màn không có phần thanh toán. Không đổi cây view nên nội dung giữ nguyên trạng thái.
    let isShown: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(isShown: Bool = true) { self.isShown = isShown }

    public func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content
                .navigationSubtitle(Text(typeSize.isAccessibilitySize || !isShown ? "" : L10n.string("payment_simulated")))
                .safeAreaInset(edge: .top, spacing: 0) {
                    if isShown && typeSize.isAccessibilitySize { header }
                }
        } else {
            content.safeAreaInset(edge: .top, spacing: 0) {
                if isShown { header }
            }
        }
    }

    private var header: some View {
        Text(L10n.string("payment_simulated"))
            .font(.footnote)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .padding(.horizontal)
            .padding(.vertical, 4)
            .background(Color(.systemGroupedBackground), ignoresSafeAreaEdges: [])  // không tràn lên tiêu đề
            .accessibilityIdentifier("payment_simulated")
    }
}
