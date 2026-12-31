import SwiftUI
import UIKit

/// Bộ màu theo hệ (docs backend, `themeId`). Bảng hex ở docs/screens.md (Android chép theo); màu nhấn trùng với
/// trang kho quà / bộ sưu tập (pokepoke-crossplatform). Đưa xuống view qua `\.pokeTheme`.
public nonisolated struct PokeTheme: Equatable, Sendable {
    public enum Kind: String, CaseIterable, Sendable {
        case standard, fire, water, grass, electric, psychic, dragon
    }

    /// Một role: `0xRRGGBB` cho light / dark.
    public struct Pair: Equatable, Sendable {
        public let light: UInt32
        public let dark: UInt32
    }

    public static let standard = PokeTheme(kind: .standard)

    public let kind: Kind

    public init(kind: Kind) { self.kind = kind }

    /// nil hoặc id app không có → bộ mặc định.
    public init(id: String?) { self.init(kind: id.flatMap(Kind.init(rawValue:)) ?? .standard) }

    public var primaryHex: Pair {
        switch kind {
        case .standard: Pair(light: 0xBE1E37, dark: 0xFF8A80)
        case .fire: Pair(light: 0xB24700, dark: 0xFFA552)
        case .water: Pair(light: 0x0B6B9E, dark: 0x6CC7F5)
        case .grass: Pair(light: 0x2E7031, dark: 0x86D489)
        case .electric: Pair(light: 0x7A5900, dark: 0xF6C945)
        case .psychic: Pair(light: 0xA8326E, dark: 0xF590C1)
        case .dragon: Pair(light: 0x4B46A8, dark: 0xB0ABFF)
        }
    }

    /// Chữ / icon trên nền `primary`.
    public var onPrimaryHex: Pair {
        Pair(light: 0xFFFFFF, dark: kind == .standard ? 0x4A0808 : 0x101216)
    }

    /// Nền nhạt; chữ trên nó là màu chữ thường (đen / trắng).
    public var primaryContainerHex: Pair {
        switch kind {
        case .standard: Pair(light: 0xFFDADC, dark: 0x7F1420)
        case .fire: Pair(light: 0xFFE4C7, dark: 0x5A2C00)
        case .water: Pair(light: 0xD3ECFA, dark: 0x003A59)
        case .grass: Pair(light: 0xD6F0D6, dark: 0x17421A)
        case .electric: Pair(light: 0xFFEDB3, dark: 0x473500)
        case .psychic: Pair(light: 0xFFE0ED, dark: 0x5E1A3D)
        case .dragon: Pair(light: 0xE6E4FF, dark: 0x2C2870)
        }
    }

    public var primary: Color { PokeColor.adaptive(primaryHex) }
    public var onPrimary: Color { PokeColor.adaptive(onPrimaryHex) }
    public var primaryContainer: Color { PokeColor.adaptive(primaryContainerHex) }
}
