import DesignSystem
import InAppMessageDomain
import Localization
import SwiftUI

/// Tin đè lên màn đang xem: `popup` ở giữa trên nền mờ, `banner` ở trên cùng, không chặn màn bên dưới.
/// Stateless: RootView nối với `InAppMessageStore`.
public struct InAppMessageView: View {
    let presented: PresentedInAppMessage
    let click: () -> Void
    let dismiss: () -> Void

    public init(presented: PresentedInAppMessage, click: @escaping () -> Void, dismiss: @escaping () -> Void) {
        self.presented = presented
        self.click = click
        self.dismiss = dismiss
    }

    public var body: some View {
        switch presented.message.template {
        case .popup:
            ZStack {
                Color.black.opacity(0.45).ignoresSafeArea().accessibilityHidden(true)
                card(imageHeight: 200)
                    .padding(24)
            }
            .accessibilityAddTraits(.isModal)
        case .banner:
            card(imageHeight: 100)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .frame(maxHeight: .infinity, alignment: .top)
        }
    }

    /// Chữ lớn không đủ chỗ thì cuộn.
    private func card(imageHeight: CGFloat) -> some View {
        ViewThatFits(in: .vertical) {
            InAppMessageCard(presented: presented, imageHeight: imageHeight, click: click, dismiss: dismiss)
            ScrollView {
                InAppMessageCard(presented: presented, imageHeight: imageHeight, click: click, dismiss: dismiss)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .frame(maxWidth: 420)
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 20))
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .shadow(radius: 12)
    }
}
