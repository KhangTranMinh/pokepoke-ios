import DesignSystem
import FeatureAuth
import FeatureCredit
import FeatureDetails
import FeatureExplore
import FeatureFavourite
import FeatureHome
import FeatureOnboarding
import FeatureProfile
import FeatureQuiz
import Localization
import Navigation
import SwiftUI

public struct RootView: View {
    private let container: AppContainer
    @Environment(\.scenePhase) private var scenePhase

    public init(container: AppContainer) { self.container = container }

    /// Bắt buộc cập nhật → thay cả cây view (sheet / cover / alert đang mở bị gỡ theo), không đóng được.
    /// Phiên đăng nhập, dữ liệu, path giữ nguyên trong container.
    public var body: some View {
        Group {
            if container.update.isUpdateRequired {
                UpdateRequiredView(updateURL: container.update.updateURL)
                    .tint(PokeColor.primary)
            } else {
                VStack(spacing: 0) {
                    if container.update.showsBanner {
                        UpdateAvailableBanner(updateURL: container.update.updateURL) { container.update.dismissBanner() }
                            .tint(PokeColor.primary)
                    }
                    tabs
                }
            }
        }
        // Một nơi duy nhất ghi screen_viewed: route trên cùng của tab đang chọn (kèm onboarding, sheet Login).
        .onChange(of: visibleScreen, initial: true) { _, screen in container.screenChanged(screen) }
        .task(id: scenePhase == .active) {
            if scenePhase == .active { await container.events.runPeriodicSend() }
        }
        .onOpenURL { container.open($0) }
        .task { await container.checkForUpdate() }
        .task { await container.featureFlags.refresh() }
        // initial: true — lúc mở app nguội không chắc có lần đổi sang .active để onChange bắt được.
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .background { container.enterBackground() }
            if phase == .active {
                container.events.enterForeground()
                Task { await container.sendHeartbeatIfNeeded() }
                Task { await container.featureFlags.refreshIfStale() }
            }
        }
        .onChange(of: container.session.session?.userId) { _, _ in
            Task { await container.sendHeartbeatIfNeeded() }
        }
    }

    private var visibleScreen: VisibleScreen? {
        container.update.isUpdateRequired ? nil : container.router.visibleScreen
    }

    private var tabs: some View {
        @Bindable var router = container.router
        return TabView(selection: $router.selectedTab) {
            Tab(L10n.string("home_tab"), systemImage: "house", value: AppTab.home) {
                AdaptiveSplit(path: $router.homePath, placeholderKey: "home_select_pokemon") {
                    HomeView(viewModel: container.home)
                } destination: { route in
                    destination(route)
                }
            }
            .accessibilityIdentifier("tab_home")
            // Không còn thẻ nào → không có tab (Router đưa về Home nếu đang đứng ở đó).
            if container.explore.isVisible {
                Tab(L10n.string("explore_tab"), systemImage: "sparkles", value: AppTab.explore) {
                    NavigationStack(path: $router.explorePath) {
                        ExploreView(viewModel: container.explore)
                            .navigationDestination(for: Route.self) {
                                destination($0).toolbarVisibility(.hidden, for: .tabBar)
                            }
                    }
                }
                .accessibilityIdentifier("tab_explore")
            }
            Tab(L10n.string("favourite_tab"), systemImage: "heart", value: AppTab.favourite) {
                AdaptiveSplit(path: $router.favouritePath, placeholderKey: "home_select_pokemon") {
                    FavouriteView(viewModel: container.favourite)
                } destination: { route in
                    destination(route)
                }
            }
            .accessibilityIdentifier("tab_favourite")
            Tab(L10n.string("profile_tab"), systemImage: "person", value: AppTab.me) {
                NavigationStack(path: $router.mePath) {
                    ProfileView(viewModel: container.profile)
                        .navigationDestination(for: Route.self) { destination($0) }
                }
            }
            .accessibilityIdentifier("tab_me")
        }
        .tabViewStyle(.sidebarAdaptable)
        .tint(PokeColor.primary)
        .fullScreenCover(isPresented: Binding(get: { !container.settings.onboardingCompleted }, set: { _ in })) {
            OnboardingView(viewModel: container.makeOnboardingViewModel())
                .tint(PokeColor.primary)  // tint của TabView không truyền vào cover / sheet
        }
        .sheet(isPresented: $router.isLoginPresented, onDismiss: { router.loginDismissed() }) {
            LoginView(viewModel: container.makeLoginViewModel())
                .tint(PokeColor.primary)
        }
        .alert(L10n.string("featureflag_paused"), isPresented: $router.isFeaturePausedPresented) {
            Button(L10n.string("designsystem_ok"), role: .cancel) {}
        }
        .onChange(of: container.session.isLoggedIn) { _, isLoggedIn in
            // Đăng xuất / 401: route cần đăng nhập không còn hợp lệ → xóa path của tab đang chọn.
            if !isLoggedIn { router.open(.init(tab: router.selectedTab)) }
        }
        .task { await container.start() }
        .task(id: container.settings.onboardingCompleted) { await container.requestNotificationPermissionIfNeeded() }
    }

    @ViewBuilder private func destination(_ route: Route) -> some View {
        switch route {
        case .details(let id): DetailsScreen(container: container, pokemonId: id)
        case .sessions: SessionsScreen(container: container)
        case .creditHistory: CreditHistoryScreen(container: container)
        case .quiz: QuizScreen(container: container)
        }
    }
}

/// iPhone (compact): một NavigationStack. iPad (regular): NavigationSplitView — cột trái là `root`,
/// cột phải là `path[0]` (vd. Details) và các route sau đó push trong cột phải.
/// Cùng một `path` cho cả hai kiểu → xoay máy / đổi kích thước cửa sổ iPad không mất vị trí.
struct AdaptiveSplit<Root: View, Destination: View>: View {
    @Binding var path: [Route]
    let placeholderKey: String
    @ViewBuilder let root: () -> Root
    @ViewBuilder let destination: (Route) -> Destination
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        if sizeClass == .regular {
            NavigationSplitView {
                root().navigationSplitViewColumnWidth(min: 340, ideal: 420, max: 520)  // đủ 2 cột card
            } detail: {
                if let first = path.first {
                    NavigationStack(path: Binding(get: { Array(path.dropFirst()) }, set: { path = [first] + $0 })) {
                        destination(first).navigationDestination(for: Route.self) { destination($0) }
                    }
                    .id(first)  // chọn Pokémon khác → stack mới
                } else {
                    ContentUnavailableView(L10n.string(placeholderKey), systemImage: "circle.circle")
                }
            }
        } else {
            NavigationStack(path: $path) {
                root().navigationDestination(for: Route.self) { destination($0) }
            }
        }
    }
}

/// Giữ ViewModel của Details suốt đời màn (`destination` được gọi lại mỗi lần body của RootView chạy).
struct DetailsScreen: View {
    @State private var viewModel: DetailsViewModel

    init(container: AppContainer, pokemonId: Int) {
        _viewModel = State(initialValue: container.makeDetailsViewModel(pokemonId: pokemonId))
    }

    var body: some View { DetailsView(viewModel: viewModel) }
}

/// Giữ ViewModel của Sessions suốt đời màn (cùng lý do với `DetailsScreen`).
struct SessionsScreen: View {
    @State private var viewModel: SessionsViewModel

    init(container: AppContainer) { _viewModel = State(initialValue: container.makeSessionsViewModel()) }

    var body: some View { SessionsView(viewModel: viewModel) }
}

/// Giữ ViewModel của lịch sử credit suốt đời màn (cùng lý do với `DetailsScreen`).
struct CreditHistoryScreen: View {
    @State private var viewModel: CreditHistoryViewModel

    init(container: AppContainer) { _viewModel = State(initialValue: container.makeCreditHistoryViewModel()) }

    var body: some View { CreditHistoryView(viewModel: viewModel) }
}

/// Giữ ViewModel của quiz suốt đời màn (cùng lý do với `DetailsScreen`).
struct QuizScreen: View {
    @State private var viewModel: QuizViewModel

    init(container: AppContainer) { _viewModel = State(initialValue: container.makeQuizViewModel()) }

    var body: some View { QuizView(viewModel: viewModel) }
}
