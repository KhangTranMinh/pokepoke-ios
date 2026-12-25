import Core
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

    /// Cờ che màn này (api.md §13); nil = luôn mở được. Route mới của Phase 3 khai cờ ở đây.
    public var feature: AppFeature? {
        switch self {
        case .details, .sessions: nil
        }
    }
}

/// Trạng thái điều hướng của cả app. RootView bind vào các thuộc tính; ViewModel gọi các hàm.
/// Luật: mở route cần đăng nhập khi chưa đăng nhập → hiện sheet Login, đăng nhập xong mới mở;
/// deeplink tới trước khi xong onboarding → giữ lại, mở sau onboarding;
/// route có cờ đang tắt (kể cả tắt khi đang ở trong màn) → về Home, báo "tính năng tạm dừng".
@MainActor @Observable
public final class Router {
    public var selectedTab: AppTab = .home
    /// Mỗi tab một path, RootView bind `$router.homePath`...
    public var homePath: [Route] = []
    public var favouritePath: [Route] = []
    public var mePath: [Route] = []
    public var isLoginPresented = false
    public var isFeaturePausedPresented = false

    @ObservationIgnored private let isLoggedIn: @MainActor () -> Bool
    @ObservationIgnored private let isOnboardingCompleted: @MainActor () -> Bool
    @ObservationIgnored private var afterLogin: Destination?
    @ObservationIgnored private var afterOnboarding: Destination?
    @ObservationIgnored private let featureOfRoute: @MainActor (Route) -> AppFeature?
    @ObservationIgnored private let isFeatureEnabled: @MainActor (AppFeature) -> Bool
    @ObservationIgnored private let waitForFeatures: @MainActor () async -> Void
    /// Đang chờ tải cờ sau đăng nhập để mở đích.
    @ObservationIgnored private(set) var pendingNavigation: Task<Void, Never>?
    @ObservationIgnored private var navigationCount = 0

    /// Đích điều hướng: một tab + các route trong tab đó.
    public struct Destination: Equatable, Sendable {
        public let tab: AppTab
        public let routes: [Route]
        public init(tab: AppTab, routes: [Route] = []) { self.tab = tab; self.routes = routes }
    }

    /// `featureOfRoute` chỉ đổi trong test.
    public init(
        isLoggedIn: @escaping @MainActor () -> Bool, isOnboardingCompleted: @escaping @MainActor () -> Bool,
        isFeatureEnabled: @escaping @MainActor (AppFeature) -> Bool = { _ in false },
        waitForFeatures: @escaping @MainActor () async -> Void = {},
        featureOfRoute: @escaping @MainActor (Route) -> AppFeature? = { $0.feature }
    ) {
        self.isLoggedIn = isLoggedIn
        self.isOnboardingCompleted = isOnboardingCompleted
        self.isFeatureEnabled = isFeatureEnabled
        self.waitForFeatures = waitForFeatures
        self.featureOfRoute = featureOfRoute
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
    /// Đích có route sau cờ: cờ xét theo user nên chờ lần tải đang chạy (`waitForFeatures`) rồi mới mở.
    public func loginSucceeded() {
        isLoginPresented = false
        guard let pending = afterLogin else { return }
        afterLogin = nil
        guard pending.routes.contains(where: { featureOfRoute($0) != nil }) else { return go(pending) }
        let count = navigationCount
        pendingNavigation = Task {
            await waitForFeatures()
            // Trong lúc chờ đã đi chỗ khác hoặc đã đăng xuất → bỏ đích.
            if count == navigationCount, isLoggedIn() { go(pending) }
        }
    }

    /// Cờ vừa đổi: gỡ các route đã tắt khỏi mọi tab; tab đang xem có route bị gỡ → về Home và báo.
    public func featuresChanged() {
        let current = selectedTab
        for tab in AppTab.allCases {
            let routes = path(tab)
            guard let index = routes.firstIndex(where: isPaused) else { continue }
            setPath(Array(routes[..<index]), for: tab)
            if tab == current { pause() }
        }
    }

    private func isPaused(_ route: Route) -> Bool {
        featureOfRoute(route).map { !isFeatureEnabled($0) } ?? false
    }

    private func pause() {
        selectedTab = .home
        homePath = []
        isFeaturePausedPresented = true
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
        navigationCount += 1
        selectedTab = destination.tab
        // Chưa đăng nhập thì chưa xét cờ của route cần đăng nhập: cờ xét theo user.
        let loginIndex = isLoggedIn() ? nil : destination.routes.firstIndex(where: \.requiresLogin)
        let routes = loginIndex.map { Array(destination.routes[..<$0]) } ?? destination.routes
        if routes.contains(where: isPaused) { return pause() }
        setPath(routes, for: destination.tab)
        if loginIndex != nil {
            afterLogin = destination
            isLoginPresented = true
        }
    }
}
