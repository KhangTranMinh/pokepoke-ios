import DesignSystem
import SwiftUI

/// Hàng cửa hàng ở tab Me: chỉ bán gói thì là icon gói, còn lại là giỏ hàng.
struct ShopEntryIcon: View {
    let entry: ShopEntry

    var body: some View {
        if entry == .subscription {
            PokeIconView(.subscription)
        } else {
            Image(systemName: "cart")
        }
    }
}
