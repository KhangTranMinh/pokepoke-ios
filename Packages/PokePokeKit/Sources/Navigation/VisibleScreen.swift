import AnalyticsDomain
import Types

/// Màn đang hiện, để ghi `screen_viewed` (docs backend). Đổi giá trị = một màn mới hiện ra:
/// cùng tên màn nhưng khác tab hoặc khác độ sâu vẫn là lần hiện khác.
public struct VisibleScreen: Equatable, Sendable {
    public let screen: ScreenName
    public let pokemonId: Int?
    let tab: AppTab?
    let depth: Int
    /// Trang nhúng chưa báo màn của nó: chưa ghi gì.
    public let isPending: Bool

    public init(_ screen: ScreenName, pokemonId: Int? = nil, tab: AppTab? = nil, depth: Int = 0, isPending: Bool = false) {
        self.isPending = isPending
        self.screen = screen
        self.pokemonId = pokemonId
        self.tab = tab
        self.depth = depth
    }
}

extension Router {
    /// Màn đang trên cùng là quiz, kho quà hay nơi trả tiền: không chen tin in-app (docs backend).
    public var blocksInAppMessage: Bool {
        switch path(selectedTab).last {
        case .quiz, .rewards, .rewardsCart, .credit, .subscription: true
        default: false
        }
    }

    /// Onboarding che tất cả, rồi tới sheet Login, rồi route trên cùng của tab đang chọn (iPad: cột Details).
    public var visibleScreen: VisibleScreen {
        if !isOnboardingCompleted() { return VisibleScreen(.onboarding) }
        if isLoginPresented { return VisibleScreen(.login) }
        let routes = path(selectedTab)
        guard let route = routes.last else {
            let root: ScreenName =
                switch selectedTab {
                case .home: .home
                case .explore: .explore
                case .favourite: .favourite
                case .me: .me
                }
            return VisibleScreen(root, tab: selectedTab)
        }
        switch route {
        case .details(let id): return VisibleScreen(.details, pokemonId: id, tab: selectedTab, depth: routes.count)
        case .sessions: return VisibleScreen(.sessions, tab: selectedTab, depth: routes.count)
        case .chatbot: return VisibleScreen(.chatbot, tab: selectedTab, depth: routes.count)
        case .quiz: return VisibleScreen(.quiz, tab: selectedTab, depth: routes.count)
        case .subscription: return VisibleScreen(.subscription, tab: selectedTab, depth: routes.count)
        case .appearance: return VisibleScreen(.appearance, tab: selectedTab, depth: routes.count)
        case .transactions: return VisibleScreen(.transactions, tab: selectedTab, depth: routes.count)
        case .credit: return VisibleScreen(.credit, tab: selectedTab, depth: routes.count)
        case .creditHistory: return VisibleScreen(.creditHistory, tab: selectedTab, depth: routes.count)
        // Tên màn do trang báo, route không tự ghi (không ghi hai lần).
        case .rewards, .rewardsCart:
            return VisibleScreen(
                rewardsScreen ?? .rewards, tab: selectedTab, depth: routes.count, isPending: rewardsScreen == nil)
        case .collection:
            return VisibleScreen(.collection, tab: selectedTab, depth: routes.count, isPending: !isCollectionReported)
        }
    }
}
