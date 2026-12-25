import Foundation

/// Định dạng dữ liệu (không phải text UI, không dịch).
public enum PokemonFormat {
    /// 25 → "#0025", 10001 → "#10001".
    public static func displayId(_ id: Int) -> String {
        let digits = String(id)
        return "#" + String(repeating: "0", count: max(0, 4 - digits.count)) + digits
    }
    /// "mr-mime" → "Mr Mime", "pikachu" → "Pikachu".
    public static func displayName(_ apiName: String) -> String {
        apiName.split(separator: "-").map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ")
    }
}
