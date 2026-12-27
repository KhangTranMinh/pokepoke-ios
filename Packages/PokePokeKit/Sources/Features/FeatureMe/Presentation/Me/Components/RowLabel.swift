import SwiftUI

/// Nhãn một hàng ở Me: mọi dòng sau tên hàng bắt đầu thẳng tên, không chui xuống dưới icon.
struct RowLabel<Icon: View>: View {
    let title: String
    /// Giá trị của hàng khi phải xuống dòng (chữ cỡ accessibility).
    var value: String? = nil
    var details: [String] = []
    @ViewBuilder let icon: Icon
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .body) private var iconWidth: CGFloat = 28

    var body: some View {
        // `Label` trong `List` cho chữ cỡ accessibility tràn xuống dưới icon: tự xếp cột.
        if typeSize.isAccessibilitySize {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                icon.frame(width: iconWidth)
                text
            }
        } else {
            Label {
                text
            } icon: {
                icon
            }
        }
    }

    private var text: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: title)
            if let value {
                Text(verbatim: value).foregroundStyle(.secondary).monospacedDigit()
            }
            ForEach(details, id: \.self) { Text(verbatim: $0).font(.footnote).foregroundStyle(.secondary) }
        }
    }
}
