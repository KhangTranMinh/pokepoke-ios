import EmbeddedShared
import Localization
import SwiftUI

/// Kho quà toàn màn hình trong stack của tab Explore: thanh điều hướng và thanh tab ẩn, trang tự vẽ nút đóng / quay lại.
/// Push (không `fullScreenCover`) để mở màn nạp credit đè lên rồi Back về đúng trang.
struct RewardsScreen: View {
    let container: AppContainer
    let startPath: String
    let make: RewardsPageFactory

    var body: some View {
        Group {
            if let client = container.httpClient {
                EmbeddedPageView(
                    make: { make(client, L10n.language, startPath, container.makeRewardsPageActions()) },
                    closed: { Task { await container.rewardsPageClosed() } })
            }
        }
        .ignoresSafeArea()  // trang tự chừa safe area
        .toolbar(.hidden, for: .navigationBar)
    }
}
