import Storage
import UIKit

enum BugSide: String, Equatable { case left, right }

/// Vị trí con bọ: bám mép trái / phải; chiều dọc lưu theo tỉ lệ 0...1 của vùng an toàn (đúng cả khi xoay / iPad đổi cỡ).
struct BugPlacement: Equatable {
    var side: BugSide
    var fraction: Double

    static let standard = BugPlacement(side: .right, fraction: 0.7)
    static let size: CGFloat = 48
    static let margin: CGFloat = 8
    /// Mép phải chừa góc dưới cho nút chatbot của app (trên thanh tab), để con bọ không che.
    static let chatbotReserve: CGFloat = 128
    static let sideKey = "debugtool.bug_side"
    static let fractionKey = "debugtool.bug_fraction"

    /// Vùng tâm nút được phép nằm.
    private static func area(_ bounds: CGRect, _ insets: UIEdgeInsets) -> CGRect {
        let inset = margin + size / 2
        let area = bounds.inset(by: insets).insetBy(dx: inset, dy: inset)
        return area.isNull || area.isEmpty ? CGRect(x: bounds.midX, y: bounds.midY, width: 0, height: 0) : area
    }

    func center(in bounds: CGRect, insets: UIEdgeInsets) -> CGPoint {
        let a = Self.area(bounds, insets)
        let y = a.minY + a.height * min(max(fraction, 0), 1)
        guard side == .right else { return CGPoint(x: a.minX, y: y) }
        return CGPoint(x: a.maxX, y: min(y, max(a.minY, a.maxY - Self.chatbotReserve)))
    }

    /// Thả nút tại `point` → bám mép gần nhất.
    static func snapped(_ point: CGPoint, in bounds: CGRect, insets: UIEdgeInsets) -> BugPlacement {
        let a = area(bounds, insets)
        let fraction = a.height > 0 ? min(max((point.y - a.minY) / a.height, 0), 1) : 0.5
        return BugPlacement(side: point.x < bounds.midX ? .left : .right, fraction: fraction)
    }

    static func load(_ store: any KeyValueStore) -> BugPlacement {
        guard let side = store.string(sideKey).flatMap(BugSide.init(rawValue:)),
            let fraction = store.string(fractionKey).flatMap(Double.init)
        else { return standard }
        return BugPlacement(side: side, fraction: fraction)
    }

    func save(_ store: any KeyValueStore) {
        store.set(side.rawValue, Self.sideKey)
        store.set(String(fraction), Self.fractionKey)
    }
}
