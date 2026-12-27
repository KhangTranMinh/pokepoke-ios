import DesignSystem
import SwiftUI
import UIKit

/// Icon thu nhỏ, cùng màu với `scripts/make-icons.swift` (không kèm dải DEV / QA).
struct AppIconPreview: View {
    /// nil = mặc định.
    let iconId: String?
    var size: CGFloat = 36

    var body: some View {
        let theme = PokeTheme(id: iconId)
        // Mặc định: nền đỏ, nửa trên đỏ sẫm. Icon phụ: nền sáng, nửa trên đậm.
        let background = iconId == nil ? theme.primaryHex.light : theme.primaryHex.dark
        let top: UInt32 = iconId == nil ? 0x7A2410 : theme.primaryHex.light
        let ball = size * 0.66
        ZStack {
            VStack(spacing: 0) {
                Color(UIColor(hex: top))
                Color.white
            }
            .frame(width: ball, height: ball)
            .clipShape(Circle())
            Rectangle().fill(outline).frame(width: ball, height: ball * 0.1)
            Circle().stroke(outline, lineWidth: ball * 0.06).frame(width: ball, height: ball)
            Circle().fill(.white).overlay { Circle().stroke(outline, lineWidth: ball * 0.06) }
                .frame(width: ball * 0.3, height: ball * 0.3)
        }
        .frame(width: size, height: size)
        .background(Color(UIColor(hex: background)), in: RoundedRectangle(cornerRadius: size * 0.22))
    }

    private var outline: Color { Color(UIColor(hex: 0x2A1410)) }
}
