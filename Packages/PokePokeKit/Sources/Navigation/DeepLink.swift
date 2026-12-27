import Foundation

/// Link đã chuẩn hóa: "pokepoke-dev://pokemon/25/" → segments ["pokemon", "25"].
public struct DeepLink: Equatable, Sendable {
    public let segments: [String]
    public init(segments: [String]) { self.segments = segments }
}

public enum DeepLinkParser {
    /// Chỉ nhận đúng `scheme` của bản đang chạy (không phân biệt hoa thường). Host là segment đầu; segment rỗng bị bỏ;
    /// chữ thường hóa; query bỏ qua. Scheme khác → nil.
    public static func parse(_ url: URL, scheme: String) -> DeepLink? {
        guard url.scheme?.lowercased() == scheme.lowercased() else { return nil }
        let host = url.host(percentEncoded: false).map { [$0] } ?? []
        let path = url.path(percentEncoded: false).split(separator: "/").map(String.init)
        return DeepLink(segments: (host + path).filter { !$0.isEmpty }.map { $0.lowercased() })
    }

    /// Bảng route (navigation.md §2). Không khớp → nil.
    public static func destination(for link: DeepLink) -> Router.Destination? {
        switch link.segments {
        case [], ["home"]: Router.Destination(tab: .home)
        case ["explore"]: Router.Destination(tab: .explore)
        case ["quiz"]: Router.Destination(tab: .explore, routes: [.quiz])
        case ["rewards"]: Router.Destination(tab: .explore, routes: [.rewards])
        case ["rewards", "cart"]: Router.Destination(tab: .explore, routes: [.rewardsCart])
        case ["collection"]: Router.Destination(tab: .explore, routes: [.collection])
        case ["chat"]: Router.Destination(tab: .home, routes: [.chat])
        case ["store"]: Router.Destination(tab: .me, routes: [.shop])
        case ["store", "subscription"]: Router.Destination(tab: .me, routes: [.subscription])
        case ["favourite"]: Router.Destination(tab: .favourite)
        case ["me"]: Router.Destination(tab: .me)
        case ["me", "sessions"]: Router.Destination(tab: .me, routes: [.sessions])
        case ["me", "credit"]: Router.Destination(tab: .me, routes: [.creditHistory])
        case let s where s.count == 2 && s[0] == "pokemon":
            Int(s[1]).flatMap { $0 > 0 ? Router.Destination(tab: .home, routes: [.details(pokemonId: $0)]) : nil }
        default: nil
        }
    }

    /// URL mở Details, dùng cho notification: "<scheme>://pokemon/<id>".
    public static func pokemonURL(id: Int, scheme: String) -> URL? { URL(string: "\(scheme)://pokemon/\(id)") }
}
