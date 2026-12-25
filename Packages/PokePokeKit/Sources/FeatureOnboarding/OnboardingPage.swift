struct OnboardingPage {
    /// SF Symbol; nil → `PokeballIcon`.
    let symbol: String?
    let titleKey: String
    let bodyKey: String

    static let all = [
        OnboardingPage(symbol: nil, titleKey: "onboarding_page1_title", bodyKey: "onboarding_page1_body"),
        OnboardingPage(symbol: "magnifyingglass", titleKey: "onboarding_page2_title", bodyKey: "onboarding_page2_body"),
        OnboardingPage(symbol: "heart.fill", titleKey: "onboarding_page3_title", bodyKey: "onboarding_page3_body"),
    ]
}
