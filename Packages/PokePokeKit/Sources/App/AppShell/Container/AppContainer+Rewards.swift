import AnalyticsDomain
import EmbeddedShared
import Navigation
import Types

extension AppContainer {
    /// Tạo mới mỗi lần mở trang. Callback của trang đã đóng (chạy muộn) không điều hướng nữa.
    func makeRewardsPageActions() -> RewardsPageActions {
        let ticket = credit.ticket()
        return RewardsPageActions(
            close: { [weak self] in
                guard let router = self?.router, router.isRewardsShown else { return }
                router.explorePath.removeLast()
            },
            openTopup: { [weak self] in
                guard let self, router.isRewardsShown else { return }
                // Cờ `topup` tắt: ở lại trang và báo (đẩy route thì Router sẽ đưa về Home).
                guard featureFlags.isEnabled(.topup) else {
                    router.isFeaturePausedPresented = true
                    return
                }
                router.push(.store)
            },
            creditChanged: { [weak self] balance in self?.credit.update(balance: balance, ticket: ticket) },
            screenViewed: { [weak self] name in
                guard let self, router.explorePath.contains(where: \.isRewards), let screen = ScreenName(rawValue: name),
                    screen == .rewards || screen == .cart
                else { return }
                // Đặt cả khi đang ở màn khác trên trang (nạp credit): quay lại thì ghi đúng màn.
                router.rewardsScreen = screen
            })
    }

    /// Trang vừa bị gỡ. Đơn đổi quà có thể đã gửi mà chưa kịp báo số dư: tải lại (host-api.md).
    func rewardsPageClosed() async {
        guard featureFlags.isEnabled(.creditBalance) else { return }
        await credit.refresh()
    }
}
