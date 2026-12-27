import DesignSystem
import Localization
import SwiftUI

public struct ProfileView: View {
    @Bindable var viewModel: ProfileViewModel

    public init(viewModel: ProfileViewModel) { self.viewModel = viewModel }

    private var appearanceAction: (() -> Void)? {
        guard viewModel.showsAppearance else { return nil }
        return { viewModel.openAppearance() }
    }

    private var promotionsRow: PromotionsRow {
        PromotionsRow(
            isOn: viewModel.promotions, isSaving: viewModel.isSavingPromotions,
            set: { value in Task { await viewModel.setPromotions(value) } })
    }

    public var body: some View {
        ProfileContent(
            session: viewModel.session, avatarImageURL: viewModel.avatarImageURL,
            avatarFrameId: viewModel.avatarFrameId,
            openAppearance: appearanceAction, appVersion: viewModel.appVersion,
            languageName: viewModel.languageName,
            isLoggingOut: viewModel.isLoggingOut, login: viewModel.login, openSessions: viewModel.openSessions,
            openLanguageSettings: viewModel.openLanguageSettings,
            credit: viewModel.showsCredit
                ? CreditSummary(
                    balance: viewModel.creditBalance, isStale: viewModel.isCreditStale,
                    hasPending: viewModel.hasPendingTopUp) : nil,
            openCredit: viewModel.openCredit,
            subscription: viewModel.showsSubscription
                ? SubscriptionSummary(planName: viewModel.planName, hasPending: viewModel.hasPendingPlan) : nil,
            openSubscription: viewModel.openSubscription,
            openTransactions: viewModel.showsPayments ? { viewModel.openTransactions() } : nil,
            sharesUsageData: $viewModel.sharesUsageData,
            promotions: viewModel.showsPromotions ? promotionsRow : nil,
            isConfirmingLogout: $viewModel.isConfirmingLogout,
            logout: { Task { await viewModel.logout() } }
        )
        .navigationTitle(L10n.string("profile_title"))
        .errorAlert($viewModel.error)
        .task(id: viewModel.showsPromotions) { await viewModel.refreshPromotions() }
        .task { await viewModel.refreshAccount() }
        .task(id: viewModel.showsAppearance) { await viewModel.refreshAppearance() }
        .task(id: viewModel.showsBalance) { await viewModel.refreshCredit() }
    }
}
