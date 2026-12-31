import Types

/// Quiz (docs backend). Cần đăng nhập và cờ `quiz`.
public protocol QuizRepository: Sendable {
    /// GET v1/quizzes/random: quiz làm dở đứng trước.
    func random() async throws(AppError) -> QuizBatch
    /// POST v1/quizzes/{id}/answer. Gửi lại cùng `optionId` an toàn (không tính thêm lượt / credit).
    func answer(quizId: Int, optionId: Int) async throws(AppError) -> QuizAnswerOutcome
}
