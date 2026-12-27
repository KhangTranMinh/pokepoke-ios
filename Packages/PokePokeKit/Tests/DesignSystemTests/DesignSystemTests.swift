import Foundation
import Testing
import UIKit

@testable import DesignSystem

@Test("grid adapts its columns") func grid() { #expect(pokemonGridColumns.count == 1) }

private func rgba(_ color: UIColor, style: UIUserInterfaceStyle = .light) -> (r: CGFloat, g: CGFloat, b: CGFloat, a: CGFloat) {
    var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
    color.resolvedColor(with: UITraitCollection(userInterfaceStyle: style)).getRed(&r, green: &g, blue: &b, alpha: &a)
    return (r, g, b, a)
}

@Test("hex 0xB8401F resolves to its RGB components with alpha 1")
func hexComponents() {
    let c = rgba(UIColor(hex: 0xB8401F))
    #expect(abs(c.r - 0xB8 / 255) < 0.001)
    #expect(abs(c.g - 0x40 / 255) < 0.001)
    #expect(abs(c.b - 0x1F / 255) < 0.001)
    #expect(c.a == 1)
}

@Test("hex black and white map to 0 and 1")
func hexExtremes() {
    let black = rgba(UIColor(hex: 0x000000))
    let white = rgba(UIColor(hex: 0xFFFFFF))
    #expect(black.r == 0 && black.g == 0 && black.b == 0)
    #expect(white.r == 1 && white.g == 1 && white.b == 1)
}

@Test("the default primary resolves differently in light and dark")
func primaryLightDark() {
    let light = rgba(UIColor(PokeTheme.standard.primary), style: .light)
    let dark = rgba(UIColor(PokeTheme.standard.primary), style: .dark)
    #expect(abs(light.r - 0xB8 / 255) < 0.001 && abs(light.g - 0x40 / 255) < 0.001 && abs(light.b - 0x1F / 255) < 0.001)
    #expect(abs(dark.r - 0xFF / 255) < 0.001 && abs(dark.g - 0xB5 / 255) < 0.001 && abs(dark.b - 0xA0 / 255) < 0.001)
}

@Test(
    "prefersWhiteText is false for light type colors",
    arguments: [
        UInt32(0xF7D02C), 0xE2BF65, 0x7AC74C, 0x96D9D6, 0xB7B7CE,
    ])
func blackTextOnLight(hex: UInt32) {
    #expect(PokeColor.prefersWhiteText(hex: hex) == false)
}

@Test(
    "prefersWhiteText is true for dark type colors",
    arguments: [
        UInt32(0x6F35FC), 0xC22E28, 0x735797, 0x705746, 0xA33EA1,
    ])
func whiteTextOnDark(hex: UInt32) {
    #expect(PokeColor.prefersWhiteText(hex: hex) == true)
}

// MARK: - Tương phản (WCAG 2.1)

private func luminance(_ hex: UInt32) -> Double {
    let c = PokeColor.components(hex: hex)
    let linear = [c.red, c.green, c.blue].map { $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
    return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
}

private func contrast(_ a: UInt32, _ b: UInt32) -> Double {
    let pair = [luminance(a), luminance(b)].sorted()
    return (pair[1] + 0.05) / (pair[0] + 0.05)
}

@Test("every theme keeps text at 4.5:1 or more in light and dark", arguments: PokeTheme.Kind.allCases)
func themeContrast(kind: PokeTheme.Kind) {
    let theme = PokeTheme(kind: kind)
    let primary = theme.primaryHex, onPrimary = theme.onPrimaryHex, container = theme.primaryContainerHex
    #expect(contrast(onPrimary.light, primary.light) >= 4.5)
    #expect(contrast(onPrimary.dark, primary.dark) >= 4.5)
    // `primary` làm chữ trên nền màn hình, nền List và nền sheet.
    for background: UInt32 in [0xFFFFFF, 0xF2F2F7] { #expect(contrast(primary.light, background) >= 4.5) }
    for background: UInt32 in [0x000000, 0x1C1C1E, 0x2C2C2E] { #expect(contrast(primary.dark, background) >= 4.5) }
    // Chữ thường trên nền nhạt.
    #expect(contrast(0x000000, container.light) >= 4.5)
    #expect(contrast(0xFFFFFF, container.dark) >= 4.5)
    // Icon `primary` trên nền nhạt (thẻ Explore): đồ họa, 3:1.
    #expect(contrast(primary.light, container.light) >= 3)
    #expect(contrast(primary.dark, container.dark) >= 3)
}

@Test("unknown or missing theme id draws the default")
func themeFallback() {
    #expect(PokeTheme(id: nil) == .standard)
    #expect(PokeTheme(id: "shadow") == .standard)
    #expect(PokeTheme(id: "Fire") == .standard)
    #expect(PokeTheme(id: "fire").kind == .fire)
    #expect(AvatarFrame(id: "neon") == nil)
    #expect(AvatarFrame(id: "gold") == .gold)
}
