import DesignSystem
import Localization
import SwiftUI

/// View con không có ViewModel → preview được với dữ liệu tĩnh.
struct OnboardingPageView: View {
    let page: OnboardingPage

    var body: some View {
        // Vừa khung → căn giữa; chữ cỡ accessibility dài hơn khung → cuộn (không bị cắt "…").
        ViewThatFits(in: .vertical) {
            content
            ScrollView { content }
                .contentMargins(.bottom, 56, for: .scrollContent)  // cuộn hết thì chữ nằm trên chấm trang
        }
    }

    private var content: some View {
        VStack(spacing: 16) {
            if let symbol = page.symbol {
                Image(systemName: symbol).font(.system(size: 80)).foregroundStyle(.tint)
            } else {
                PokeballIcon(size: 80)
            }
            Text(L10n.string(page.titleKey)).font(.title.bold()).multilineTextAlignment(.center)
            Text(L10n.string(page.bodyKey)).multilineTextAlignment(.center).foregroundStyle(.secondary)
        }
        .padding()
    }
}
