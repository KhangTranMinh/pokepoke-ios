import InAppDomain

extension AppContainer {
    /// Nút của tin: đóng, rồi mở link như deeplink (cùng luật đăng nhập, cờ). Link lạ → chỉ đóng.
    func clickInAppMessage() {
        guard let url = InAppLink.url(inApp.clicked(), scheme: config.deeplinkScheme) else { return }
        links.open(url)
    }
}
