import SwiftUI
import UIKit

/// Bảng màu cố định của app (tông đỏ san hô + navy), mỗi role có bản light / dark.
/// `primary` / `onPrimary` / `primaryContainer` đổi theo giao diện hệ → `PokeTheme` (`@Environment(\.pokeTheme)`).
public enum PokeColor {
    /// Icon credit: luôn màu vàng, không đổi theo giao diện hệ.
    static let goldHex = PokeTheme.Pair(light: 0xA87200, dark: 0xFFC72C)
    /// Như `gold`, dạng hex: trang đa nền tảng cần số.
    public static var goldPair: PokeTheme.Pair { goldHex }
    public static let gold = adaptive(goldHex)
    public static let secondary = adaptive(light: 0x3D5A80, dark: 0xA9C7F0)
    public static let tertiaryContainer = adaptive(light: 0xFFDEA6, dark: 0x5C4200)
    public static let surfaceContainer = adaptive(light: 0xFCEAE5, dark: 0x271D1B)

    /// Chữ trắng nếu độ sáng `0.299R + 0.587G + 0.114B < 0.5`, ngược lại chữ đen.
    public nonisolated static func prefersWhiteText(hex: UInt32) -> Bool {
        let (r, g, b) = components(hex: hex)
        return 0.299 * r + 0.587 * g + 0.114 * b < 0.5
    }

    /// Tách `0xRRGGBB` thành R, G, B trong [0, 1].
    nonisolated static func components(hex: UInt32) -> (red: Double, green: Double, blue: Double) {
        (Double((hex >> 16) & 0xFF) / 255, Double((hex >> 8) & 0xFF) / 255, Double(hex & 0xFF) / 255)
    }

    /// `nonisolated` + `@Sendable`: UIKit resolve màu động ngoài main thread (render thread của SwiftUI);
    /// closure mặc định `@MainActor` sẽ trap `dispatch_assert_queue` (xem decisions.md, I06a).
    nonisolated static func adaptive(_ pair: PokeTheme.Pair) -> Color { adaptive(light: pair.light, dark: pair.dark) }

    private nonisolated static func adaptive(light: UInt32, dark: UInt32) -> Color {
        Color(
            UIColor { @Sendable trait in
                trait.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light)
            })
    }
}

extension View {
    /// `.borderedProminent` với chữ `onPrimary` của bộ màu đang dùng (đủ tương phản ở cả light / dark).
    public func pokeProminentButton() -> some View { modifier(PokeProminentButton()) }
}

private struct PokeProminentButton: ViewModifier {
    @Environment(\.pokeTheme) private var theme

    func body(content: Content) -> some View {
        content.buttonStyle(.borderedProminent).foregroundStyle(theme.onPrimary)
    }
}

extension UIColor {
    /// `UIColor(hex: 0xBE1E37)`; alpha mặc định 1. Public: FeatureDetails dùng cho màu type (I07).
    public nonisolated convenience init(hex: UInt32, alpha: CGFloat = 1) {
        let c = PokeColor.components(hex: hex)
        self.init(red: c.red, green: c.green, blue: c.blue, alpha: alpha)
    }
}

#Preview("Colors") { PokeColorSwatches() }
#Preview("Colors dark") { PokeColorSwatches().preferredColorScheme(.dark) }

private struct PokeColorSwatches: View {
    private let roles: [(String, Color)] = [
        ("primary", PokeTheme.standard.primary), ("primaryContainer", PokeTheme.standard.primaryContainer),
        ("secondary", PokeColor.secondary), ("tertiaryContainer", PokeColor.tertiaryContainer),
        ("surfaceContainer", PokeColor.surfaceContainer),
    ]

    var body: some View {
        VStack(spacing: 8) {
            ForEach(roles, id: \.0) { role in
                RoundedRectangle(cornerRadius: 8).fill(role.1).frame(height: 36)
                    .overlay { Text(verbatim: role.0).font(.caption) }
            }
        }
        .padding()
        .background(Color(.systemBackground))
    }
}
