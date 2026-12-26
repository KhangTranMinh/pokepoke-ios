import Navigation
import Observation
import OnboardingDomain
import Types

@MainActor @Observable
public final class OnboardingViewModel {
    public static let pageCount = 3
    public var page = 0  // TabView(.page) bind trực tiếp
    public var isLastPage: Bool { page == Self.pageCount - 1 }

    @ObservationIgnored private let settings: AppSettings
    @ObservationIgnored private let router: Router

    public init(settings: AppSettings, router: Router) {
        self.settings = settings
        self.router = router
    }

    /// Nút Next: trang cuối → xong.
    public func next() {
        if isLastPage { finish() } else { page += 1 }
    }

    /// Nút Skip / Get started. RootView đóng cover khi `onboardingCompleted` thành true.
    public func finish() {
        guard !settings.onboardingCompleted else { return }
        settings.onboardingCompleted = true
        router.onboardingFinished()
    }
}
