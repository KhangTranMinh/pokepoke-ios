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
            store: viewModel.showsStore ? StoreRows(hasPending: viewModel.hasPendingPayment) : nil,
            openStore: viewModel.openStore, openTransactions: viewModel.openTransactions,
            sharesUsageData: $viewModel.sharesUsageData,
            isConfirmingLogout: $viewModel.isConfirmingLogout,
            logout: { Task { await viewModel.logout() } }
        )
        .navigationTitle(L10n.string("profile_title"))
        .task { await viewModel.refreshAccount() }
        .task(id: viewModel.showsCredit) { await viewModel.refreshCredit() }
    }
}
