import DesignSystem
import UIKit

/// 12 vai màu app đưa vào hai trang đa nền tảng (pokepoke-crossplatform, host-api.md "Màu"), `0xRRGGBB` đã giải
/// theo sáng / tối. Màu nhấn từ `PokeTheme`; màu trung tính là của màn native (nền nhóm của hệ thống) để trang khớp
/// với màn xung quanh. Màu hệ thống không đủ tương phản thì dùng bản đậm / nhạt hơn.
public struct EmbeddedPalette: Equatable, Sendable {
    public let background, surface, inset, text, muted, outline: Int32
    public let accent, onAccent, container, onContainer, gold, error: Int32

    public init(theme: PokeTheme, isDark: Bool) {
        func pick(_ pair: PokeTheme.Pair) -> UInt32 { isDark ? pair.dark : pair.light }
        let traits = UITraitCollection(userInterfaceStyle: isDark ? .dark : .light)
        let accent = pick(theme.primaryHex)
        background = Int32(Self.hex(.systemGroupedBackground, traits))
        surface = Int32(Self.hex(.secondarySystemGroupedBackground, traits))
        inset = Int32(Self.hex(.tertiarySystemGroupedBackground, traits))
        text = Int32(Self.hex(.label, traits))
        // `secondaryLabel` trong suốt, đặc lại chỉ khoảng 3:1.
        muted = isDark ? 0xAEAEB2 : 0x636366
        outline = Int32(Self.hex(.opaqueSeparator, traits))
        self.accent = Int32(accent)
        onAccent = Int32(pick(theme.onPrimaryHex))
        container = Int32(pick(theme.primaryContainerHex))
        onContainer = Int32(Self.hex(.label, traits))
        gold = Int32(pick(PokeColor.goldPair))
        // `systemRed` light chỉ khoảng 3,5:1.
        error = isDark ? 0xFF6961 : 0xD70015
    }

    private static func hex(_ color: UIColor, _ traits: UITraitCollection) -> UInt32 {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        color.resolvedColor(with: traits).getRed(&r, green: &g, blue: &b, alpha: &a)
        return [r, g, b].reduce(0) { $0 << 8 | UInt32((min(max($1, 0), 1) * 255).rounded()) }
    }

    /// Tương phản WCAG 2.1.
    static func contrast(_ a: UInt32, _ b: UInt32) -> Double {
        func luminance(_ hex: UInt32) -> Double {
            let linear = [16, 8, 0].map { shift -> Double in
                let value = Double((hex >> shift) & 0xFF) / 255
                return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
        }
        let pair = [luminance(a), luminance(b)].sorted()
        return (pair[1] + 0.05) / (pair[0] + 0.05)
    }
}
