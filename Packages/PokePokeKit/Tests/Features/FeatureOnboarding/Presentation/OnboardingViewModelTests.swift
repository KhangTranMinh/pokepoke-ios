import Navigation
import OnboardingDomain
import TestSupport
import Testing
import Types

@testable import FeatureOnboarding

@Test("next walks the pages, last page finishes and opens the waiting deeplink")
func finish() {
    let settings = AppSettings(store: InMemoryKeyValueStore())
    let router = Router(isLoggedIn: { true }, isOnboardingCompleted: { settings.onboardingCompleted })
    router.open(.init(tab: .me))  // tới trước khi xong onboarding → chờ
    let viewModel = OnboardingViewModel(settings: settings, router: router)
    viewModel.next()
    viewModel.next()
    #expect(viewModel.isLastPage)
    #expect(!settings.onboardingCompleted)
    viewModel.next()
    #expect(settings.onboardingCompleted)
    #expect(router.selectedTab == .me)
}
