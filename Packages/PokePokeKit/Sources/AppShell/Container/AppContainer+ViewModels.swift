import AuthDomain
import FeatureAppearance
import FeatureAuth
import FeatureChatbot
import FeatureCredit
import FeatureDetails
import FeatureMe
import FeatureOnboarding
import FeaturePayment
import FeatureQuiz
import FlagDomain
import Navigation
import PaymentDomain

/// ViewModel của màn không phải tab gốc: mỗi lần gọi một object mới (view giữ bằng `@State`), trừ chatbot.
/// `init` của ViewModel không được có tác dụng phụ: SwiftUI gọi lại khi body chạy rồi bỏ object mới.
extension AppContainer {
    func makeOnboardingViewModel() -> OnboardingViewModel { OnboardingViewModel(settings: settings, router: router) }
    func makeLoginViewModel() -> LoginViewModel { LoginViewModel(session: session, google: google, router: router) }

    /// Tạo mới mỗi lần mở Sessions.
    func makeSessionsViewModel() -> SessionsViewModel { SessionsViewModel(session: session) }

    /// Tạo mới mỗi lần mở trang Credit.
    func makeCreditViewModel() -> CreditViewModel {
        CreditViewModel(credit: credit, featureFlags: featureFlags)
    }

    func makeCreditHistoryViewModel() -> CreditHistoryViewModel {
        CreditHistoryViewModel(repository: repositories.credit, session: session)
    }

    /// Tạo mới mỗi lần mở quiz.
    func makeQuizViewModel() -> QuizViewModel {
        QuizViewModel(
            repository: repositories.quiz, session: session, credit: credit, featureFlags: featureFlags, router: router)
    }

    /// Tạo mới mỗi lần mở trang Credit (phần nạp).
    func makeTopUpViewModel() -> TopUpViewModel {
        TopUpViewModel(repository: repositories.payment, payments: payments, session: session, featureFlags: featureFlags)
    }

    /// Tạo mới mỗi lần mở màn gói.
    func makeSubscriptionViewModel() -> SubscriptionViewModel {
        let appearance = appearance
        return SubscriptionViewModel(
            repository: repositories.payment, payments: payments, session: session,
            planChanged: { await appearance.refresh() })
    }

    /// Tạo mới mỗi lần mở màn avatar & giao diện.
    func makeAppearanceViewModel() -> AppearanceViewModel {
        AppearanceViewModel(
            store: appearance, appIcon: appIcon, payment: repositories.payment, pokemon: repositories.pokemon, session: session,
            featureFlags: featureFlags, router: router)
    }

    /// Tạo mới mỗi lần mở lịch sử giao dịch.
    func makeTransactionsViewModel(filter: TransactionFilter) -> TransactionsViewModel {
        TransactionsViewModel(filter: filter, repository: repositories.payment, session: session)
    }

    /// Tạo mới mỗi lần mở Details (có nút tim vì truyền `favourites`).
    func makeDetailsViewModel(pokemonId: Int) -> DetailsViewModel {
        DetailsViewModel(pokemonId: pokemonId, repository: repositories.pokemon, favourites: favourites, router: router)
    }

    // MARK: - Chatbot

    /// Nút nổi: cờ chatbot bật và tab đang ở gốc (bàn phím do View xét). Chưa đăng nhập vẫn hiện.
    func showsChatbotButton(in tab: AppTab) -> Bool {
        featureFlags.isEnabled(.chatbot) && router.path(tab).isEmpty
    }

    /// Cùng một hội thoại cho tới khi rời màn chatbot hoặc đổi user.
    func currentChatbotViewModel() -> ChatbotViewModel {
        if let chatbotViewModel, chatbotViewModel.owner == session.session?.userId { return chatbotViewModel }
        let new = ChatbotViewModel(
            repository: repositories.chatbot, session: session, credit: credit, featureFlags: featureFlags, router: router)
        chatbotViewModel = new
        return new
    }

    var isChatbotOpen: Bool { AppTab.allCases.contains { router.path($0).contains(.chatbot) } }

    /// RootView gọi khi `isChatbotOpen` đổi: mở lại là hội thoại trống.
    func chatbotOpenChanged() {
        if !isChatbotOpen { chatbotViewModel = nil }
    }
}
