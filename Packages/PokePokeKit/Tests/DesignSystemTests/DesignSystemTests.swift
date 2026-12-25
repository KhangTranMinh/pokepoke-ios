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

@Test("PokeColor.primary resolves differently in light and dark")
func primaryLightDark() {
    let light = rgba(UIColor(PokeColor.primary), style: .light)
    let dark = rgba(UIColor(PokeColor.primary), style: .dark)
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
