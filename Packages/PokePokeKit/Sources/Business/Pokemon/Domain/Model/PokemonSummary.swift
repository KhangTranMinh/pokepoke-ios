import Foundation

/// Model Domain không có conformance mã hoá JSON (Encodable / Decodable): cách lưu là việc của PokemonData (PokemonSummaryRecord, PokemonDetailRecord).
/// thumbnailURL: list / grid / favourite / cây tiến hóa; imageURL: header Details. URL tuyệt đối do backend trả.
public struct PokemonSummary: Equatable, Hashable, Sendable {
    public let id: Int
    public let name: String  // key API, vd. "mr-mime"; hiển thị qua PokemonFormat.displayName
    public let imageURL: URL
    public let thumbnailURL: URL
    public init(id: Int, name: String, imageURL: URL, thumbnailURL: URL) {
        self.id = id; self.name = name; self.imageURL = imageURL; self.thumbnailURL = thumbnailURL
    }
}
