import DesignSystem
import Domain
import Foundation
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

/// Ngày giờ theo ngôn ngữ app.
func profileDateTime(_ date: Date) -> String {
    date.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened).locale(Locale(identifier: L10n.language)))
}

/// Nội dung hàng Credit; nil ở `ProfileContent` = ẩn.
struct CreditSummary {
    let balance: Int?
    let isStale: Bool
}

/// Hàng nạp credit và lịch sử giao dịch; nil ở `ProfileContent` = ẩn.
struct StoreRows {
    let hasPending: Bool
}

/// Không biết ViewModel → preview được.
struct ProfileContent: View {
    let session: Session?
    let appVersion: String
    let languageName: String
    let isLoggingOut: Bool
    let login: () -> Void
    let openSessions: () -> Void
    let openLanguageSettings: () -> Void
    var credit: CreditSummary? = nil
    var openCredit: () -> Void = {}
    var store: StoreRows? = nil
    var openStore: () -> Void = {}
    var openTransactions: () -> Void = {}
    var sharesUsageData: Binding<Bool> = .constant(true)
    @Binding var isConfirmingLogout: Bool
    let logout: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        List {
            Section {
                if let session {
                    AccountRow(session: session)
                    Button(action: openSessions) {
                        HStack {
                            Label(L10n.string("profile_sessions_title"), systemImage: "lock")
                            Spacer()
                            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                        }
                        .contentShape(Rectangle())
                    }
                    .foregroundStyle(.primary)
                    .accessibilityIdentifier("profile_sessions")
                } else {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(L10n.string("profile_login_title")).font(.headline)
                        Button(L10n.string("profile_login_action"), action: login)
                            .pokeProminentButton()
                            .accessibilityIdentifier("profile_login")
                    }
                    .padding(.vertical, 4)
                }
            }
            if credit != nil || store != nil {
                Section {
                    if let credit {
                        Button(action: openCredit) { CreditRow(credit: credit) }
                            .foregroundStyle(.primary)
                            .accessibilityIdentifier("profile_credit")
                    }
                    if let store {
                        Button(action: openStore) {
                            LinkRow(
                                title: L10n.string("profile_store"), systemImage: "cart",
                                detail: store.hasPending ? L10n.string("profile_store_pending") : nil)
                        }
                        .foregroundStyle(.primary)
                        .accessibilityIdentifier("profile_store")
                        Button(action: openTransactions) {
                            LinkRow(title: L10n.string("transactions_title"), systemImage: "list.bullet.rectangle")
                        }
                        .foregroundStyle(.primary)
                        .accessibilityIdentifier("profile_transactions")
                    }
                }
            }
            Section {
                Button(action: openLanguageSettings) {
                    // Chữ cỡ accessibility: không đủ chỗ một hàng → xếp dọc (không bẻ chữ giữa từ).
                    if typeSize.isAccessibilitySize {
                        VStack(alignment: .leading, spacing: 4) {
                            Label(L10n.string("profile_language"), systemImage: "globe")
                            Text(verbatim: languageName).foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    } else {
                        HStack {
                            Label(L10n.string("profile_language"), systemImage: "globe")
                            Spacer()
                            Text(verbatim: languageName).foregroundStyle(.secondary)
                        }
                        .contentShape(Rectangle())
                    }
                }
                .foregroundStyle(.primary)
                .accessibilityIdentifier("profile_language")
            } footer: {
                Text(L10n.string("profile_language_footer"))
            }
            Section {
                Toggle(isOn: sharesUsageData) {
                    Label(L10n.string("profile_share_usage"), systemImage: "chart.bar")
                }
                .accessibilityIdentifier("profile_share_usage")
            } footer: {
                Text(L10n.string("profile_share_usage_footer"))
            }
            Section {
                LabeledContent(L10n.string("profile_version")) { Text(verbatim: appVersion) }
            }
            if session != nil {
                Section {
                    Button(role: .destructive) {
                        isConfirmingLogout = true
                    } label: {
                        HStack {
                            Text(L10n.string("profile_logout"))
                            Spacer()
                            if isLoggingOut { ProgressView() }
                        }
                    }
                    .disabled(isLoggingOut)
                    .accessibilityIdentifier("profile_logout")
                    // Gắn vào chính nút: từ iOS 26 confirmationDialog hiện dạng popover trỏ vào view nguồn;
                    // gắn vào cả màn thì mũi tên trỏ vào đầu List.
                    .confirmationDialog(
                        L10n.string("profile_logout_confirm_title"), isPresented: $isConfirmingLogout,
                        titleVisibility: .visible
                    ) {
                        Button(L10n.string("profile_logout"), role: .destructive, action: logout)
                        Button(L10n.string("designsystem_cancel"), role: .cancel) {}
                    } message: {
                        Text(L10n.string("profile_logout_confirm_message"))
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .frame(maxWidth: 700)
        .frame(maxWidth: .infinity)
    }
}

struct CreditRow: View {
    let credit: CreditSummary

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Label(L10n.string("profile_credit"), systemImage: "bitcoinsign.circle")
                if credit.isStale {
                    Text(L10n.string("profile_credit_stale")).font(.footnote).foregroundStyle(.secondary)
                }
            }
            Spacer()
            if let balance = credit.balance {
                Text(verbatim: balance.formatted(.number.locale(Locale(identifier: L10n.language))))
                    .foregroundStyle(.secondary).monospacedDigit()
            }
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
        }
        .contentShape(Rectangle())
    }
}

struct LinkRow: View {
    let title: String
    let systemImage: String
    var detail: String? = nil

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Label(title, systemImage: systemImage)
                if let detail {
                    Text(verbatim: detail).font(.footnote).foregroundStyle(.secondary)
                }
            }
            Spacer()
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
        }
        .contentShape(Rectangle())
    }
}

struct AccountRow: View {
    let session: Session

    var body: some View {
        HStack(spacing: 16) {
            Text(verbatim: String(session.displayName.first.map { String($0).uppercased() } ?? ""))
                .font(.title2.weight(.semibold))
                .frame(width: 56, height: 56)
                .background(PokeColor.primaryContainer, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: session.displayName).font(.headline)
                Text(verbatim: session.email).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                Text(L10n.string("profile_logged_in_at", profileDateTime(session.loggedInAt)))
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

private let previewSession = Session(
    userId: "u1", email: "ash@example.com", displayName: "Ash Ketchum",
    loggedInAt: Date(timeIntervalSince1970: 1_766_000_000))

#Preview("Logged in") {
    NavigationStack {
        ProfileContent(
            session: previewSession, appVersion: "0.1.0 (1)", languageName: "English", isLoggingOut: false,
            login: {}, openSessions: {}, openLanguageSettings: {},
            isConfirmingLogout: .constant(false), logout: {}
        )
        .navigationTitle(L10n.string("profile_title"))
    }
}
#Preview("Logged out dark") {
    NavigationStack {
        ProfileContent(
            session: nil, appVersion: "0.1.0 (1)", languageName: "English", isLoggingOut: false,
            login: {}, openSessions: {}, openLanguageSettings: {},
            isConfirmingLogout: .constant(false), logout: {}
        )
        .navigationTitle(L10n.string("profile_title"))
    }
    .preferredColorScheme(.dark)
}
