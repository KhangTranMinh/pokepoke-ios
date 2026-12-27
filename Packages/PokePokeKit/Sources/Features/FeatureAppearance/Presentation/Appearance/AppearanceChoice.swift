import AppearanceDomain

/// Một hàng khung / giao diện trên màn chọn.
struct AppearanceChoice: Equatable, Identifiable {
    /// nil = mặc định.
    let itemId: String?
    /// Đang được hưởng (đánh dấu chọn).
    let isCurrent: Bool
    /// Đã lưu nhưng chưa được hưởng (hết gói): mua lại thì tự dùng lại.
    let isWaiting: Bool
    /// Gói cần có khi bị khóa; nil = chọn được.
    let lockedPlan: String?

    var id: String { itemId ?? "" }

    /// Mục mặc định rồi các mục server có mà app cũng có (`known`), đúng thứ tự server.
    /// `plan`: gói đang có; `.some(nil)` = không có gói; `nil` = chưa biết → không khóa gì, để server trả lời.
    static func list(
        options: [AppearanceOption], known: (String) -> Bool, current: String?, saved: String?, plan: String??
    ) -> [AppearanceChoice] {
        // Id đang dùng mà app không có → đang vẽ mặc định, đánh dấu mục mặc định.
        let shown = current.flatMap { known($0) ? $0 : nil }
        let first = AppearanceChoice(itemId: nil, isCurrent: shown == nil, isWaiting: false, lockedPlan: nil)
        return [first]
            + options.filter { known($0.id) }.map { option in
                AppearanceChoice(
                    itemId: option.id, isCurrent: shown == option.id,
                    isWaiting: shown != option.id && saved == option.id,
                    lockedPlan: isLocked(option.requiredPlan, plan: plan) ? option.requiredPlan : nil)
            }
    }

    private static func isLocked(_ required: String, plan: String??) -> Bool {
        guard case .some(let plan) = plan else { return false }
        return rank(required) > rank(plan)
    }

    /// Gói lớn mở mọi thứ của gói nhỏ; id lạ → 0.
    private static func rank(_ plan: String?) -> Int {
        switch plan {
        case "monthly": 1
        case "yearly": 2
        default: 0
        }
    }
}
