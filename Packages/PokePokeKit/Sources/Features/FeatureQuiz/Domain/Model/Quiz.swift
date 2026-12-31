import Foundation

/// Quiz "Pokémon nào đây?" (docs backend). Response không chứa đáp án cho tới khi quiz xong.
public struct Quiz: Equatable, Sendable, Identifiable {
    public let id: Int
    /// Ảnh bóng đen; tên file là chuỗi ngẫu nhiên.
    public let imageURL: URL
    public let options: [QuizOption]
    public let attemptsLeft: Int
    /// Lựa chọn đã thử và sai: khóa sẵn.
    public let wrongOptionIds: Set<Int>
    public init(id: Int, imageURL: URL, options: [QuizOption], attemptsLeft: Int, wrongOptionIds: Set<Int> = []) {
        self.id = id; self.imageURL = imageURL; self.options = options; self.attemptsLeft = attemptsLeft
        self.wrongOptionIds = wrongOptionIds
    }
}

public struct QuizOption: Equatable, Sendable, Identifiable {
    public let id: Int
    public let name: String  // key API, hiển thị qua PokemonFormat.displayName
    public init(id: Int, name: String) { self.id = id; self.name = name }
}
