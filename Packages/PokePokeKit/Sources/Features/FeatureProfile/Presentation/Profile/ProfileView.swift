import DesignSystem
import Localization
import SwiftUI

public struct ProfileView: View {
    @Bindable var viewModel: ProfileViewModel

    public init(viewModel: ProfileViewModel) { self.viewModel = viewModel }

    public var body: some View {
        ProfileContent(
            session: viewModel.session, appVersion: viewModel.appVersion, languageName: viewModel.languageName,
            isLoggingOut: viewModel.isLoggingOut, login: viewModel.login, openSessions: viewModel.openSessions,
            openLanguageSettings: viewModel.openLanguageSettings,
            credit: viewModel.showsCredit ? CreditSummary(balance: viewModel.creditBalance, isStale: viewModel.isCreditStale) : nil,
            openCredit: viewModel.openCredit,
            shop: viewModel.shopEntry.map { ShopRows(entry: $0, hasPending: viewModel.hasPendingPayment) },
            openShop: viewModel.openShop, openTransactions: viewModel.openTransactions,
            sharesUsageData: $viewModel.sharesUsageData,
            isConfirmingLogout: $viewModel.isConfirmingLogout,
            logout: { Task { await viewModel.logout() } }
        )
        .navigationTitle(L10n.string("profile_title"))
        .task { await viewModel.refreshAccount() }
        .task(id: viewModel.showsCredit) { await viewModel.refreshCredit() }
    }
}
