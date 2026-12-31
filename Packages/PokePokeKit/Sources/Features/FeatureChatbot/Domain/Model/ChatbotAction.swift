import Foundation

/// Nút mở màn của app (docs backend). Giá trị lạ bị bỏ khi đọc response.
public enum ChatbotAction: String, Equatable, Sendable {
    case openQuiz = "open_quiz"
    case openTopup = "open_topup"
}
