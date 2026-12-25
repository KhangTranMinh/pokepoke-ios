import Localization
import SwiftUI

/// Mọi màn thanh toán đều nói đây là mô phỏng.
struct SimulatedNotice: View {
    var body: some View {
        Label(L10n.string("store_simulated"), systemImage: "info.circle")
            .font(.footnote)
            .foregroundStyle(.secondary)
            .accessibilityIdentifier("store_simulated")
    }
}
