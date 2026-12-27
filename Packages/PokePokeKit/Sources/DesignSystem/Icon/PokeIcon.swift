import SwiftUI

/// Mỗi khái niệm một icon, khai ở đúng chỗ này (docs/screens.md, "Icon"). Vẽ bằng `PokeIconView`.
public enum PokeIcon: CaseIterable, Sendable {
    case credit, chatbot, subscription, transactions, promotions, appearance

    enum Source: Equatable {
        case symbol(String)
        /// Ảnh vector template trong `Resources/Icons.xcassets`: SF Symbols không có hình này.
        case asset(String)
    }

    var source: Source {
        switch self {
        case .credit: .asset("pokeball")
        case .chatbot: .asset("robot")
        case .subscription: .symbol("star")
        case .transactions:
            // `receipt` chỉ có từ iOS 18.2.
            if #available(iOS 18.2, *) { .symbol("receipt") } else { .symbol("scroll") }
        case .promotions: .symbol("megaphone")
        case .appearance: .symbol("paintpalette")
        }
    }

    static var assetBundle: Bundle { .module }
}
