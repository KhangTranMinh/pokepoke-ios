import AuthDomain
import FlagDomain
import Navigation
import Observation

/// Tab Explore: giới thiệu tính năng, không gọi API nào. Đăng nhập do `Router` lo khi mở màn đích.
@MainActor @Observable
public final class ExploreViewModel {
    @ObservationIgnored private let allCards: [ExploreCard]
    private let session: SessionStore
    private let featureFlags: FeatureFlagsStore
    @ObservationIgnored private let router: Router

    public init(cards: [ExploreCard], session: SessionStore, featureFlags: FeatureFlagsStore, router: Router) {
        allCards = cards
        self.session = session
        self.featureFlags = featureFlags
        self.router = router
    }

    public var cards: [ExploreCard] { allCards.filter { $0.isVisible { featureFlags.isEnabled($0) } } }
    /// Không thẻ nào → ẩn cả tab.
    public var isVisible: Bool { !cards.isEmpty }
    public var showsLoginHint: Bool { !session.isLoggedIn }

    /// Chưa đăng nhập → sheet Login, xong mở thẳng màn đích; đóng sheet thì ở lại Explore.
    /// `show` (không `push`): bấm hai lần không chồng hai màn.
    public func open(_ card: ExploreCard) { router.show(card.route, in: .explore) }
}
