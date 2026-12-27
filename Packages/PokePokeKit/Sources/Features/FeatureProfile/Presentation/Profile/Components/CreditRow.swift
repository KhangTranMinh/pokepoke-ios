import DesignSystem
import Localization
import SwiftUI

struct CreditRow: View {
    let credit: CreditSummary

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Label {
                    Text(L10n.string("profile_credit"))
                } icon: {
                    PokeIconView(.credit)
                }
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
