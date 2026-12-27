import SwiftUI
import UIKit

/// Bộ màu theo hệ (api.md §20, `themeId`). Bảng hex ở docs/screens.md (Android chép theo); màu nhấn trùng với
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
        case .standard: Pair(light: 0xB8401F, dark: 0xFFB5A0)
        case .fire: Pair(light: 0xB3421A, dark: 0xFF9B73)
        case .water: Pair(light: 0x0B6B9E, dark: 0x6CC7F5)
        case .grass: Pair(light: 0x2E7031, dark: 0x86D489)
        case .electric: Pair(light: 0x7A5900, dark: 0xF6C945)
        case .psychic: Pair(light: 0xA8326E, dark: 0xF590C1)
        case .dragon: Pair(light: 0x4B46A8, dark: 0xB0ABFF)
        }
    }

    /// Chữ / icon trên nền `primary`.
    public var onPrimaryHex: Pair {
        Pair(light: 0xFFFFFF, dark: kind == .standard ? 0x5F1500 : 0x101216)
    }

    /// Nền nhạt; chữ trên nó là màu chữ thường (đen / trắng).
    public var primaryContainerHex: Pair {
        switch kind {
        case .standard: Pair(light: 0xFFDBD1, dark: 0x8F2A0B)
        case .fire: Pair(light: 0xFFE3D7, dark: 0x5C2109)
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
