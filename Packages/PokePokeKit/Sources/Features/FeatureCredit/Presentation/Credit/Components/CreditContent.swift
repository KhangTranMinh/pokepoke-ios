import Localization
import SwiftUI

/// Không biết ViewModel → preview được.
struct CreditContent<TopUp: View>: View {
    var showsBalance = true
    var balance: Int?
    var isStale = false
    var openHistory: () -> Void = {}
    @ViewBuilder let topUp: TopUp

    var body: some View {
        List {
            if showsBalance {
                Section { BalanceCard(balance: balance, isStale: isStale) }
            }
            topUp
            if showsBalance {
                Section {
                    Button(action: openHistory) {
                        HStack {
                            Text(L10n.string("credit_history_title"))
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                                .accessibilityHidden(true)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("credit_history_row")
                }
            }
        }
        .listStyle(.insetGrouped)
        .frame(maxWidth: 700)
        .frame(maxWidth: .infinity)
    }
}
