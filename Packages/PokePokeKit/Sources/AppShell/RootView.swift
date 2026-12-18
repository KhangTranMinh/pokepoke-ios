import DesignSystem
import FeatureAuth
import FeatureDetails
import FeatureHome
import FeatureOnboarding
import Localization
import Navigation
import SwiftUI

public struct RootView: View {
    private let container: AppContainer

    public init(container: AppContainer) { self.container = container }

    public var body: some View {
        @Bindable var router = container.router
        TabView(selection: $router.selectedTab) {
            Tab(L10n.string("home_tab"), systemImage: "house", value: AppTab.home) {
                AdaptiveSplit(path: $router.homePath, placeholderKey: "home_select_pokemon") {
                    HomeView(viewModel: container.home)
                } destination: { route in
                    destination(route)
                }
            }
            .accessibilityIdentifier("tab_home")
            Tab(L10n.string("favourite_tab"), systemImage: "heart", value: AppTab.favourite) {
                AdaptiveSplit(path: $router.favouritePath, placeholderKey: "home_select_pokemon") {
                    Text(verbatim: "favourite").accessibilityIdentifier("tab_root_favourite")   // I08: FavouriteView
                } destination: { route in
                    destination(route)
                }
            }
            .accessibilityIdentifier("tab_favourite")
            Tab(L10n.string("profile_tab"), systemImage: "person", value: AppTab.me) {
                NavigationStack(path: $router.mePath) {
                    Text(verbatim: "me").accessibilityIdentifier("tab_root_me")                  // I09: ProfileView
                        .navigationDestination(for: Route.self) { destination($0) }
                }
            }
            .accessibilityIdentifier("tab_me")
        }
        .tabViewStyle(.sidebarAdaptable)
        .tint(PokeColor.primary)
        .fullScreenCover(isPresented: Binding(get: { !container.settings.onboardingCompleted }, set: { _ in })) {
            OnboardingView(viewModel: container.makeOnboardingViewModel())
                .tint(PokeColor.primary)     // tint của TabView không truyền vào cover / sheet
        }
        .sheet(isPresented: $router.isLoginPresented, onDismiss: { router.loginDismissed() }) {
            LoginView(viewModel: container.makeLoginViewModel())
                .tint(PokeColor.primary)
        }
        .onOpenURL { container.open($0) }
        .task { await container.start() }
    }

    @ViewBuilder private func destination(_ route: Route) -> some View {
        switch route {
        case .details(let id): DetailsScreen(container: container, pokemonId: id)
        case .sessions: Text(verbatim: "sessions")                                                          // I09: SessionsView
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
                root().navigationSplitViewColumnWidth(min: 340, ideal: 420, max: 520)   // đủ 2 cột card
            } detail: {
                if let first = path.first {
                    NavigationStack(path: Binding(get: { Array(path.dropFirst()) }, set: { path = [first] + $0 })) {
                        destination(first).navigationDestination(for: Route.self) { destination($0) }
                    }
                    .id(first)                       // chọn Pokémon khác → stack mới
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
