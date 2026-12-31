import Foundation

/// Một dòng quyền lợi (docs backend). `0` = không có, `-1` = tất cả.
public struct PlanBenefit: Equatable, Sendable, Identifiable {
    /// `key` lạ không có case → tầng Data bỏ dòng đó.
    public enum Key: String, Sendable {
        case rewardDiscountPercent = "reward_discount_percent"
        case quizRetries = "quiz_retries"
        case avatarFrames = "avatar_frames"
        case themes
        case appIcons = "app_icons"
    }

    public static let all = -1

    public let key: Key
    public let platforms: [String]
    public let free: Int
    public let monthly: Int
    public let yearly: Int

    public var id: Key { key }
    public var isAvailableOnIOS: Bool { platforms.contains("ios") }

    public init(key: Key, platforms: [String], free: Int, monthly: Int, yearly: Int) {
        self.key = key; self.platforms = platforms; self.free = free; self.monthly = monthly; self.yearly = yearly
    }
}
