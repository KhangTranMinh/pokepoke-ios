import Observation

/// Tab cấp cao nhất, theo thứ tự hiển thị.
public enum AppTab: String, Hashable, Sendable, CaseIterable { case home, favourite, me }

/// Màn được push trong một tab.
public enum Route: Hashable, Sendable {
    case details(pokemonId: Int)
    case sessions

    /// Cần đăng nhập trước khi mở (giống app Android).
    public var requiresLogin: Bool {
        switch self {
        case .details, .sessions: true
        }
    }
}

/// Trạng thái điều hướng của cả app. RootView bind vào các thuộc tính; ViewModel gọi các hàm.
/// Luật: mở route cần đăng nhập khi chưa đăng nhập → hiện sheet Login, đăng nhập xong mới mở;
/// deeplink tới trước khi xong onboarding → giữ lại, mở sau onboarding.
@MainActor @Observable
public final class Router {
    public var selectedTab: AppTab = .home
    /// Mỗi tab một path, RootView bind `$router.homePath`...
    public var homePath: [Route] = []
    public var favouritePath: [Route] = []
    public var mePath: [Route] = []
    public var isLoginPresented = false

    @ObservationIgnored private let isLoggedIn: @MainActor () -> Bool
    @ObservationIgnored private let isOnboardingCompleted: @MainActor () -> Bool
    @ObservationIgnored private var afterLogin: Destination?
    @ObservationIgnored private var afterOnboarding: Destination?

    /// Đích điều hướng: một tab + các route trong tab đó.
    public struct Destination: Equatable, Sendable {
        public let tab: AppTab
        public let routes: [Route]
        public init(tab: AppTab, routes: [Route] = []) { self.tab = tab; self.routes = routes }
    }

    public init(isLoggedIn: @escaping @MainActor () -> Bool, isOnboardingCompleted: @escaping @MainActor () -> Bool) {
        self.isLoggedIn = isLoggedIn
        self.isOnboardingCompleted = isOnboardingCompleted
    }

    public func path(_ tab: AppTab) -> [Route] {
        switch tab {
        case .home: homePath
        case .favourite: favouritePath
        case .me: mePath
        }
    }

    private func setPath(_ routes: [Route], for tab: AppTab) {
        switch tab {
        case .home: homePath = routes
        case .favourite: favouritePath = routes
        case .me: mePath = routes
        }
    }

    /// Mở màn từ gốc của tab (bấm item trong lưới). Thay cả path: trên iPad, cột detail đổi sang Pokémon mới.
    public func show(_ route: Route, in tab: AppTab) { go(Destination(tab: tab, routes: [route])) }

    /// Push thêm trong tab đang chọn (bấm stage tiến hóa trong Details, Me → Sessions).
    public func push(_ route: Route) {
        go(Destination(tab: selectedTab, routes: path(selectedTab) + [route]))
    }

    /// Chọn tab + đặt path (deeplink, notification). Chưa xong onboarding → để dành.
    public func open(_ destination: Destination) {
        guard isOnboardingCompleted() else { afterOnboarding = destination; return }
        go(destination)
    }

    /// Mở sheet Login mà không có đích chờ (nút "Đăng nhập" ở tab Favourite / Me).
    public func presentLogin() {
        afterLogin = nil
        isLoginPresented = true
    }

    /// Sheet Login báo đăng nhập xong: đóng sheet, mở đích đang chờ.
    public func loginSucceeded() {
        isLoginPresented = false
        if let pending = afterLogin {
            afterLogin = nil
            go(pending)
        }
    }

    /// Đóng sheet Login (nút đóng hoặc vuốt xuống): bỏ đích đang chờ.
    public func loginDismissed() {
        isLoginPresented = false
        afterLogin = nil
    }

    /// Onboarding xong: mở deeplink đã để dành (nếu có).
    public func onboardingFinished() {
        if let pending = afterOnboarding {
            afterOnboarding = nil
            go(pending)
        }
    }

    /// Phần route chạy được ngay; gặp route cần đăng nhập → dừng ở đó, mở Login, đăng nhập xong mở cả đích.
    private func go(_ destination: Destination) {
        selectedTab = destination.tab
        if !isLoggedIn(), let index = destination.routes.firstIndex(where: \.requiresLogin) {
            setPath(Array(destination.routes[..<index]), for: destination.tab)
            afterLogin = destination
            isLoginPresented = true
        } else {
            setPath(destination.routes, for: destination.tab)
        }
    }
}
