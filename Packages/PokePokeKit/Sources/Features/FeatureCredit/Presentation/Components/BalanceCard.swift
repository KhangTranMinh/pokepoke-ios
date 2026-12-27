import DesignSystem
import Localization
import SwiftUI

/// Số dư credit, thẻ nền theo màu chủ đề.
struct BalanceCard: View {
    /// nil = chưa biết.
    let balance: Int?
    let isStale: Bool
    @Environment(\.pokeTheme) private var theme

    var body: some View {
        HStack(spacing: 16) {
            PokeIconView(.credit, size: 40)
            VStack(alignment: .leading, spacing: 2) {
                if let balance {
                    Text(verbatim: balance.formatted(.number.locale(Locale(identifier: L10n.language))))
                        .font(.largeTitle.bold().monospacedDigit())
                } else if isStale {
                    Text(verbatim: "—").font(.largeTitle.bold())
                } else {
                    ProgressView()
                }
                Text(L10n.string("credit_balance_label")).font(.subheadline).foregroundStyle(.secondary)
                if isStale {
                    Text(L10n.string("profile_credit_stale")).font(.footnote).foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 8)
        .listRowBackground(theme.primaryContainer)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("credit_balance")
    }
}
