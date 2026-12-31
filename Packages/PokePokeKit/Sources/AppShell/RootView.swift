import DesignSystem
import EmbeddedShared
import FeatureAppearance
import FeatureAuth
import FeatureChatbot
import FeatureCredit
import FeatureDetails
import FeatureExplore
import FeatureFavourite
import FeatureHome
import FeatureInAppMessage
import FeatureMe
import FeatureOnboarding
import FeaturePayment
import FeatureQuiz
import Localization
import Navigation
import SwiftUI

public struct RootView: View {
    private let container: AppContainer
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.horizontalSizeClass) private var sizeClass

    private let makeRewardsPage: RewardsPageFactory
    private let makeCollectionPage: CollectionPageFactory

    /// App target dựng trang CMP (`RewardsHost`) và trang Flutter (`CollectionHost`), để `AppShell` không link framework.
    public init(
        container: AppContainer, makeRewardsPage: @escaping RewardsPageFactory,
        makeCollectionPage: @escaping CollectionPageFactory
    ) {
        self.container = container
        self.makeRewardsPage = makeRewardsPage
        self.makeCollectionPage = makeCollectionPage
    }

    /// Bắt buộc cập nhật → thay cả cây view (sheet / cover / alert đang mở bị gỡ theo), không đóng được.
    /// Phiên đăng nhập, dữ liệu, path giữ nguyên trong container.
    public var body: some View {
        Group {
            if container.update.isUpdateRequired {
                UpdateRequiredView(updateURL: container.update.updateURL)
                    .tint(theme.primary)
            } else {
                VStack(spacing: 0) {
                    if container.update.showsBanner {
                        UpdateAvailableBanner(updateURL: container.update.updateURL) { container.update.dismissBanner() }
                            .tint(theme.primary)
                    }
                    tabs
                }
            }
        }
        // Tin in-app (docs backend) đè lên màn đang xem; store chỉ đưa ra khi không có sheet / alert nào.
        .overlay {
            if let presented = container.inAppMessage.presented {
                InAppMessageView(
                    presented: presented, click: container.clickInAppMessage, dismiss: container.inAppMessage.dismissed
                )
                .tint(theme.primary)
            }
        }
        // Thanh toán thành công / lỗi mua: alert trên mọi màn, chờ sheet đóng hẳn (PaymentAlertPresenter).
        .paymentAlerts(container.paymentAlerts)
        // Giao diện theo hệ (docs backend): đổi là vẽ lại ngay, kể cả sheet / cover.
        .environment(\.pokeTheme, theme)
        // Một nơi duy nhất ghi screen_viewed: route trên cùng của tab đang chọn (kèm onboarding, sheet Login).
        .onChange(of: visibleScreen, initial: true) { _, screen in
            container.lifecycle.screenChanged(screen)
            container.inAppMessage.screenChanged(
                blocksShownMessage: screen == nil || container.router.isLoginPresented || container.router.blocksInAppMessage)
        }
        .task(id: scenePhase == .active) {
            if scenePhase == .active { await container.events.runPeriodicSend() }
        }
        .onOpenURL { container.links.open($0) }
        .task { await container.lifecycle.checkForUpdate() }
        .task { await container.featureFlags.refresh() }
        // initial: true — lúc mở app nguội không chắc có lần đổi sang .active để onChange bắt được.
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .background { container.lifecycle.enterBackground() }
            if phase == .active { container.lifecycle.enterForeground() }
            if phase == .inactive { container.lifecycle.resignActive() }
        }
        .onChange(of: container.session.session?.userId) { _, _ in
            Task { await container.lifecycle.sendHeartbeatIfNeeded() }
        }
    }

    private var theme: PokeTheme { PokeTheme(id: container.appearance.themeId) }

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
                        .chatbotButton(isVisible: showsChatbotButton(.home, split: false)) { openChatbot() }
                } destination: { route in
                    destination(route)
                }
                .chatbotButton(isVisible: showsChatbotButton(.home, split: true), inset: false) { openChatbot() }
            }
            .accessibilityIdentifier("tab_home")
            // Không còn thẻ nào → không có tab (Router đưa về Home nếu đang đứng ở đó).
            if container.explore.isVisible {
                Tab(L10n.string("explore_tab"), systemImage: "sparkles", value: AppTab.explore) {
                    NavigationStack(path: $router.explorePath) {
                        ExploreView(viewModel: container.explore)
                            .chatbotButton(isVisible: container.showsChatbotButton(in: .explore)) { openChatbot() }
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
                        .chatbotButton(isVisible: showsChatbotButton(.favourite, split: false)) { openChatbot() }
                } destination: { route in
                    destination(route)
                }
                .chatbotButton(isVisible: showsChatbotButton(.favourite, split: true), inset: false) { openChatbot() }
            }
            .accessibilityIdentifier("tab_favourite")
            Tab(L10n.string("me_tab"), systemImage: "person", value: AppTab.me) {
                NavigationStack(path: $router.mePath) {
                    MeView(viewModel: container.me)
                        .chatbotButton(isVisible: container.showsChatbotButton(in: .me)) { openChatbot() }
                        .navigationDestination(for: Route.self) { destination($0) }
                }
            }
            .accessibilityIdentifier("tab_me")
        }
        .tabViewStyle(.sidebarAdaptable)
        .tint(theme.primary)
        .fullScreenCover(isPresented: Binding(get: { !container.settings.onboardingCompleted }, set: { _ in })) {
            OnboardingView(viewModel: container.makeOnboardingViewModel())
                .tint(theme.primary)  // tint của TabView không truyền vào cover / sheet
        }
        .sheet(isPresented: $router.isLoginPresented, onDismiss: { router.loginDismissed() }) {
            LoginView(viewModel: container.makeLoginViewModel())
                .tint(theme.primary)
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
        .task { await container.lifecycle.start() }
        .onChange(of: container.isChatbotOpen) { _, _ in container.chatbotOpenChanged() }
        .task(id: container.settings.onboardingCompleted) { await container.lifecycle.requestNotificationPermissionIfNeeded() }
    }

    /// Home / Favourite trên iPad là split view: nút nằm ở góc màn hình (ngoài split), không ở cột trái.
    private func showsChatbotButton(_ tab: AppTab, split: Bool) -> Bool {
        (sizeClass == .regular) == split && container.showsChatbotButton(in: tab)
    }

    private func openChatbot() { container.router.push(.chatbot) }

    /// Màn giữ ViewModel của mình bằng `@State`: hàm này chạy lại mỗi lần body của RootView chạy,
    /// object mới bị bỏ, object đầu tiên của màn được giữ.
    @ViewBuilder private func destination(_ route: Route) -> some View {
        switch route {
        case .details(let id): DetailsView(viewModel: container.makeDetailsViewModel(pokemonId: id))
        case .sessions: SessionsView(viewModel: container.makeSessionsViewModel())
        case .credit:
            CreditPage(
                credit: container.makeCreditViewModel(), topUp: container.makeTopUpViewModel(),
                openHistory: openCreditHistory)
        case .creditHistory: CreditHistoryView(viewModel: container.makeCreditHistoryViewModel())
        case .quiz: QuizView(viewModel: container.makeQuizViewModel())
        case .subscription:
            SubscriptionView(viewModel: container.makeSubscriptionViewModel())
        case .transactions: TransactionsView(makeViewModel: container.makeTransactionsViewModel)
        case .appearance: AppearanceView(viewModel: container.makeAppearanceViewModel())
        // Hai nhánh riêng: deeplink đổi điểm vào thì dựng trang mới.
        case .rewards: container.makeRewardsScreen(startPath: "rewards", make: makeRewardsPage)
        case .rewardsCart: container.makeRewardsScreen(startPath: "rewards/cart", make: makeRewardsPage)
        case .collection: container.makeCollectionScreen(make: makeCollectionPage)
        case .chatbot:
            // Ô nhập nằm sát đáy: iPhone ẩn thanh tab.
            ChatbotView(viewModel: container.currentChatbotViewModel())
                .toolbarVisibility(sizeClass == .regular ? .automatic : .hidden, for: .tabBar)
        }
    }

    private func openCreditHistory() { container.router.push(.creditHistory) }
}
