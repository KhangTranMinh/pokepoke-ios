import DesignSystem
import EmbeddedShared
import FeatureAuth
import FeatureExplore
import FeatureFavourite
import FeatureHome
import FeatureOnboarding
import FeatureProfile
import FeatureShop
import Localization
import Navigation
import SwiftUI

public struct RootView: View {
    private let container: AppContainer
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.horizontalSizeClass) private var sizeClass

    private let makeRewardsPage: RewardsPageFactory

    /// `makeRewardsPage`: App target dựng trang CMP (`RewardsHost`), để `AppShell` không link framework.
    public init(container: AppContainer, makeRewardsPage: @escaping RewardsPageFactory) {
        self.container = container
        self.makeRewardsPage = makeRewardsPage
    }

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
                Task { await container.payments.refresh() }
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
        @Bindable var payments = container.payments
        return TabView(selection: $router.selectedTab) {
            Tab(L10n.string("home_tab"), systemImage: "house", value: AppTab.home) {
                AdaptiveSplit(path: $router.homePath, placeholderKey: "home_select_pokemon") {
                    HomeView(viewModel: container.home)
                        .chatButton(isVisible: showsChatButton(.home, split: false)) { openChat() }
                } destination: { route in
                    destination(route)
                }
                .chatButton(isVisible: showsChatButton(.home, split: true), inset: false) { openChat() }
            }
            .accessibilityIdentifier("tab_home")
            // Không còn thẻ nào → không có tab (Router đưa về Home nếu đang đứng ở đó).
            if container.explore.isVisible {
                Tab(L10n.string("explore_tab"), systemImage: "sparkles", value: AppTab.explore) {
                    NavigationStack(path: $router.explorePath) {
                        ExploreView(viewModel: container.explore)
                            .chatButton(isVisible: container.showsChatButton(in: .explore)) { openChat() }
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
                        .chatButton(isVisible: showsChatButton(.favourite, split: false)) { openChat() }
                } destination: { route in
                    destination(route)
                }
                .chatButton(isVisible: showsChatButton(.favourite, split: true), inset: false) { openChat() }
            }
            .accessibilityIdentifier("tab_favourite")
            Tab(L10n.string("profile_tab"), systemImage: "person", value: AppTab.me) {
                NavigationStack(path: $router.mePath) {
                    ProfileView(viewModel: container.profile)
                        .chatButton(isVisible: container.showsChatButton(in: .me)) { openChat() }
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
        // Ở RootView: rời màn nạp hay đổi bố cục iPad không làm mất trang đang mở. Trên view riêng vì đã có sheet Login.
        .background {
            Color.clear.sheet(item: $payments.checkout, onDismiss: { Task { await payments.pageClosed() } }) { page in
                CheckoutView(url: page.url) { payments.checkout = nil }
                    .ignoresSafeArea()
            }
        }
        .alert(L10n.string("featureflag_paused"), isPresented: $router.isFeaturePausedPresented) {
            Button(L10n.string("designsystem_ok"), role: .cancel) {}
        }
        .onChange(of: container.session.isLoggedIn) { _, isLoggedIn in
            // Đăng xuất / 401: route cần đăng nhập không còn hợp lệ → xóa path của tab đang chọn.
            if !isLoggedIn { router.open(.init(tab: router.selectedTab)) }
        }
        .task { await container.start() }
        .onChange(of: container.isChatOpen) { _, _ in container.chatOpenChanged() }
        .task(id: container.settings.onboardingCompleted) { await container.requestNotificationPermissionIfNeeded() }
    }

    /// Home / Favourite trên iPad là split view: nút nằm ở góc màn hình (ngoài split), không ở cột trái.
    private func showsChatButton(_ tab: AppTab, split: Bool) -> Bool {
        (sizeClass == .regular) == split && container.showsChatButton(in: tab)
    }

    private func openChat() { container.router.push(.chat) }

    @ViewBuilder private func destination(_ route: Route) -> some View {
        switch route {
        case .details(let id): DetailsScreen(container: container, pokemonId: id)
        case .sessions: SessionsScreen(container: container)
        case .creditHistory: CreditHistoryScreen(container: container)
        case .quiz: QuizScreen(container: container)
        case .store: StoreScreen(container: container)
        case .transactions: TransactionsScreen(container: container)
        // Hai nhánh riêng: deeplink đổi điểm vào thì dựng trang mới.
        case .rewards: RewardsScreen(container: container, startPath: "rewards", make: makeRewardsPage)
        case .rewardsCart: RewardsScreen(container: container, startPath: "rewards/cart", make: makeRewardsPage)
        case .chat:
            // Ô nhập nằm sát đáy: iPhone ẩn thanh tab.
            ChatScreen(container: container)
                .toolbarVisibility(sizeClass == .regular ? .automatic : .hidden, for: .tabBar)
        }
    }
}
