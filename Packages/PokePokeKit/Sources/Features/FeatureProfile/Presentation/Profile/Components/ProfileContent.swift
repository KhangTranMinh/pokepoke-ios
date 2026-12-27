import AuthDomain
import DesignSystem
import Localization
import SwiftUI

/// Nội dung hàng Credit; nil ở `ProfileContent` = ẩn.
struct CreditSummary {
    let balance: Int?
    let isStale: Bool
}

/// Hàng cửa hàng và lịch sử giao dịch; nil ở `ProfileContent` = ẩn.
struct ShopRows {
    var entry: ShopEntry = .credits
    let hasPending: Bool
}

/// Công tắc tin khuyến khích; nil ở `ProfileContent` = ẩn.
struct PromotionsRow {
    /// nil = chưa biết: công tắc khóa.
    let isOn: Bool?
    var isSaving = false
    var set: (Bool) -> Void = { _ in }
}

/// Không biết ViewModel → preview được.
struct ProfileContent: View {
    let session: Session?
    var avatarImageURL: URL? = nil
    var avatarFrameId: String? = nil
    /// nil = ẩn hàng.
    var openAppearance: (() -> Void)? = nil
    let appVersion: String
    let languageName: String
    let isLoggingOut: Bool
    let login: () -> Void
    let openSessions: () -> Void
    let openLanguageSettings: () -> Void
    var credit: CreditSummary? = nil
    var openCredit: () -> Void = {}
    var shop: ShopRows? = nil
    var openShop: () -> Void = {}
    var openTransactions: () -> Void = {}
    var sharesUsageData: Binding<Bool> = .constant(true)
    var promotions: PromotionsRow? = nil
    @Binding var isConfirmingLogout: Bool
    let logout: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        List {
            Section {
                if let session {
                    AccountRow(session: session, avatarImageURL: avatarImageURL, avatarFrameId: avatarFrameId)
                    if let openAppearance {
                        Button(action: openAppearance) {
                            LinkRow(title: L10n.string("appearance_title")) { PokeIconView(.appearance) }
                        }
                        .foregroundStyle(.primary)
                        .accessibilityIdentifier("profile_appearance")
                    }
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
            if credit != nil || shop != nil {
                Section {
                    if let credit {
                        Button(action: openCredit) { CreditRow(credit: credit) }
                            .foregroundStyle(.primary)
                            .accessibilityIdentifier("profile_credit")
                    }
                    if let shop {
                        Button(action: openShop) {
                            LinkRow(
                                title: L10n.string(shop.entry.titleKey),
                                detail: shop.hasPending ? L10n.string("profile_shop_pending") : nil
                            ) { ShopEntryIcon(entry: shop.entry) }
                        }
                        .foregroundStyle(.primary)
                        .accessibilityIdentifier("profile_shop")
                        Button(action: openTransactions) {
                            LinkRow(title: L10n.string("transactions_title")) { PokeIconView(.transactions) }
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
            if let promotions {
                Section {
                    Toggle(isOn: Binding(get: { promotions.isOn ?? false }, set: promotions.set)) {
                        Label {
                            Text(L10n.string("profile_promotions"))
                        } icon: {
                            PokeIconView(.promotions)
                        }
                    }
                    .disabled(promotions.isOn == nil || promotions.isSaving)
                    .accessibilityIdentifier("profile_promotions")
                } footer: {
                    Text(L10n.string("profile_promotions_footer"))
                }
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
