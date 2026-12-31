import DesignSystem
import Foundation
import Testing

@testable import EmbeddedShared

@Suite("Colours handed to the cross-platform pages (cross-platform docs)")
struct EmbeddedPaletteTests {
    private func contrast(_ a: Int32, _ b: Int32) -> Double {
        EmbeddedPalette.contrast(UInt32(a), UInt32(b))
    }

    @Test("every pair the contract names is readable", arguments: PokeTheme.Kind.allCases, [false, true])
    func readable(kind: PokeTheme.Kind, isDark: Bool) {
        let p = EmbeddedPalette(theme: PokeTheme(kind: kind), isDark: isDark)
        var pairs: [(String, Int32, Int32)] = [
            ("accent/background", p.accent, p.background), ("accent/surface", p.accent, p.surface),
            ("onAccent/accent", p.onAccent, p.accent), ("onContainer/container", p.onContainer, p.container),
            ("error/background", p.error, p.background), ("error/surface", p.error, p.surface),
        ]
        for (name, back) in [("background", p.background), ("surface", p.surface), ("inset", p.inset)] {
            pairs += [("text/\(name)", p.text, back), ("muted/\(name)", p.muted, back)]
        }
        for (name, front, back) in pairs { #expect(contrast(front, back) >= 4.5, "\(name)") }
        #expect(contrast(p.gold, p.background) >= 3)
        #expect(contrast(p.gold, p.surface) >= 3)
        let lowest = pairs.map { contrast($0.1, $0.2) }.min() ?? 0
        print("palette \(kind.rawValue) \(isDark ? "dark" : "light") min \(String(format: "%.2f", lowest))")
    }

    @Test("default and Fire differ in their accents and share the neutrals")
    func defaultAndFire() {
        let standard = EmbeddedPalette(theme: .standard, isDark: false)
        let fire = EmbeddedPalette(theme: PokeTheme(kind: .fire), isDark: false)
        #expect(standard.accent == 0xBE1E37 && fire.accent == 0xB24700)
        #expect(standard.container != fire.container)
        #expect(standard.surface == fire.surface && standard.text == fire.text && standard.muted == fire.muted)
    }
}
