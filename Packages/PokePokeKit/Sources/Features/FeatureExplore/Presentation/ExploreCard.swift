import FlagDomain
import Navigation
import Types

/// Một lối vào của tab Explore. Text lấy theo `id`: `explore_<id>_title` / `_text` / `_action`.
public struct ExploreCard: Identifiable, Equatable, Sendable {
    public let id: String
    /// Màn mở khi bấm thẻ. Cần đăng nhập hay không và cờ che thẻ đều theo route.
    public let route: Route
    public let systemImage: String

    public init(id: String, route: Route, systemImage: String) {
        self.id = id
        self.route = route
        self.systemImage = systemImage
    }

    /// Thẻ ẩn khi cờ của màn đích tắt.
    public func isVisible(isEnabled: (AppFeature) -> Bool) -> Bool { route.features.isEmpty || route.features.contains(where: isEnabled) }

    /// Thẻ theo thứ tự hiển thị; thêm tính năng = thêm một dòng ở đây (quiz: I27, kho quà: I29, bộ sưu tập: I30).
    public static let all: [ExploreCard] = [
        ExploreCard(id: "quiz", route: .quiz, systemImage: "questionmark.circle"),
        ExploreCard(id: "rewards", route: .rewards, systemImage: "gift"),
        ExploreCard(id: "collection", route: .collection, systemImage: "rectangle.stack"),
    ]
}
