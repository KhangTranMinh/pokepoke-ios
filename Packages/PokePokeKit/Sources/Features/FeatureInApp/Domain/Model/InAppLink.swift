import Foundation

/// Link của tin: chỉ các đường dẫn api.md §22 cho phép. Ngoài danh sách → nút chỉ đóng.
public enum InAppLink {
    private static let paths: Set<String> = [
        "home", "explore", "quiz", "chat", "rewards", "rewards/cart", "collection", "store", "store/subscription", "me",
        "me/credit", "favourite",
    ]

    public static func url(_ link: String?, scheme: String) -> URL? {
        guard let link, paths.contains(link) || isPokemon(link) else { return nil }
        return URL(string: "\(scheme)://\(link)")
    }

    private static func isPokemon(_ link: String) -> Bool {
        link.wholeMatch(of: /pokemon\/[1-9][0-9]{0,5}/) != nil
    }
}
