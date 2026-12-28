import Localization
import PaymentDomain
import SwiftUI

/// "Nạp credit" | "Gói", ghim trên đầu danh sách.
struct TransactionFilterPicker: View {
    @Binding var selected: TransactionFilter

    var body: some View {
        Picker(L10n.string("transactions_title"), selection: $selected) {
            ForEach(TransactionFilter.allCases, id: \.self) { filter in
                Text(L10n.string("transactions_tab_\(filter.rawValue)")).tag(filter)
            }
        }
        .pickerStyle(.segmented)
        .frame(maxWidth: 668)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(Color(.systemGroupedBackground), ignoresSafeAreaEdges: [])
        .accessibilityIdentifier("transactions_filter")
    }
}
