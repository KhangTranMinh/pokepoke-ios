import DesignSystem
import Localization
import SwiftUI

/// Một mục khung / giao diện: tên, gói cần có, dấu chọn hoặc khóa.
struct ChoiceRow<Leading: View>: View {
    let title: String
    let choice: AppearanceChoice
    /// false: mục khóa không dẫn đi đâu (cờ `subscription` tắt).
    let canOpenSubscription: Bool
    let isDisabled: Bool
    let action: () -> Void
    @ViewBuilder let leading: Leading

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                leading.accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: title)
                    if let subtitle { Text(verbatim: subtitle).font(.footnote).foregroundStyle(.secondary) }
                }
                Spacer()
                if choice.isCurrent {
                    Image(systemName: "checkmark").fontWeight(.semibold).accessibilityHidden(true)
                } else if choice.lockedPlan != nil {
                    Image(systemName: "lock.fill").foregroundStyle(.secondary).accessibilityHidden(true)
                }
            }
            .contentShape(Rectangle())
        }
        .foregroundStyle(.primary)
        .disabled(isDisabled || (choice.lockedPlan != nil && !canOpenSubscription))
        .accessibilityAddTraits(choice.isCurrent ? .isSelected : [])
    }

    private var subtitle: String? {
        let parts = [
            choice.lockedPlan.map(requiredPlanText),
            choice.isWaiting ? L10n.string("appearance_waiting") : nil,
        ].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}
