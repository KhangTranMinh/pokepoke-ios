import Foundation

/// Link của tin: chỉ các đường dẫn docs backend cho phép. Ngoài danh sách → nút chỉ đóng.
public enum InAppMessageLink {
    private static let paths: Set<String> = [
        "home", "explore", "quiz", "chatbot", "rewards", "rewards/cart", "collection", "me",
        "me/credit", "me/subscription", "favourite",
    ]

    public static func url(_ link: String?, scheme: String) -> URL? {
        guard let link, paths.contains(link) || isPokemon(link) else { return nil }
        return URL(string: "\(scheme)://\(link)")
    }

    private static func isPokemon(_ link: String) -> Bool {
        link.wholeMatch(of: /pokemon\/[1-9][0-9]{0,5}/) != nil
    }
}
