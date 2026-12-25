import UIKit

/// Window phủ toàn màn, trong suốt: chỉ giữ chạm vào nút con bọ và debug menu; chạm chỗ khác rơi xuống app.
final class PassthroughWindow: UIWindow {
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let hit = super.hitTest(point, with: event)
        return hit === rootViewController?.view ? nil : hit
    }
}
