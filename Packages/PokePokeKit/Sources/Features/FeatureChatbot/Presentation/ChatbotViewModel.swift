import AuthDomain
import ChatbotDomain
import CreditDomain
import FlagDomain
import Foundation
import Navigation
import Observation
import Types

/// Một dòng trong hội thoại.
public struct ChatbotMessage: Identifiable, Equatable, Sendable {
    public enum Content: Equatable, Sendable {
        case user(String)
        case assistant([ChatbotBubble], actions: [ChatbotAction])
    }
    public let id: Int
    public let content: Content
}

/// Chatbot (docs backend). Hội thoại chỉ nằm trong object này; server quyết câu trả lời, giá và số dư.
@MainActor @Observable
public final class ChatbotViewModel {
    public enum Phase: Equatable {
        case loading
        case ready
        case failed(AppError)
    }

    /// Giới hạn của server: code point sau trim.
    public static let maxLength = 200

    public private(set) var phase: Phase = .loading
    public private(set) var messages: [ChatbotMessage] = []
    public private(set) var suggestions: [String] = []
    /// Giá một câu được tính, lấy từ `intro`.
    public private(set) var creditCost = 0
    public var draft = ""
    public private(set) var isSending = false
    /// Câu cuối gửi lỗi: `retry()` gửi lại đúng mã và chữ cũ.
    public private(set) var sendError: AppError?
    /// Câu trả lời vừa tới (không tính lời chào): View đọc cho VoiceOver.
    public private(set) var latestAnswerID: Int?
    /// Câu trả lời đang được "gõ" dần.
    public private(set) var typingID: Int?

    /// Chỉ hiện số dư khi cờ credit bật (như tab Me, quiz).
    public var balance: Int? { featureFlags.isEnabled(.creditBalance) ? credit.balance : nil }

    public var draftLength: Int { trimmedDraft.unicodeScalars.count }
    public var canSend: Bool { phase == .ready && !isSending && (1...Self.maxLength).contains(draftLength) }
    private var trimmedDraft: String { draft.trimmingCharacters(in: .whitespacesAndNewlines) }

    private struct Question {
        let messageId: String
        let text: String
        /// Dòng câu hỏi trong `messages`.
        let row: Int
        /// Dòng trả lời có nút hành động (hết credit): hỏi lại được cùng mã.
        var resendableRow: Int?
    }

    /// Dòng trả lời đang có nút "Hỏi lại".
    public var resendableRow: Int? { isSending ? nil : question?.resendableRow }

    @ObservationIgnored private let repository: any ChatbotRepository
    @ObservationIgnored private let session: SessionStore
    private let credit: CreditStore
    private let featureFlags: FeatureFlagsStore
    @ObservationIgnored private let router: Router
    @ObservationIgnored private let makeMessageID: @Sendable () -> String
    /// Hội thoại thuộc về user này; đổi user thì mọi kết quả tới sau bị bỏ.
    @ObservationIgnored public let owner: String?
    private var question: Question?
    @ObservationIgnored private var context = ""
    @ObservationIgnored private var rowCount = 0
    @ObservationIgnored private var isLoading = false

    public init(
        repository: any ChatbotRepository, session: SessionStore, credit: CreditStore,
        featureFlags: FeatureFlagsStore, router: Router,
        makeMessageID: @escaping @Sendable () -> String = { UUID().uuidString }
    ) {
        self.repository = repository
        self.session = session
        self.credit = credit
        self.featureFlags = featureFlags
        self.router = router
        self.makeMessageID = makeMessageID
        owner = session.session?.userId
    }

    private var isOwnerCurrent: Bool { session.session?.userId == owner }

    /// `.task` của màn: chỉ tải lời chào một lần (quay lại từ Details giữ nguyên hội thoại).
    public func start() async {
        if phase != .ready { await load() }
    }

    public func load() async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        phase = .loading
        let ticket = credit.ticket()
        do throws(AppError) {
            let intro = try await repository.intro()
            guard isOwnerCurrent else { return }
            credit.update(balance: intro.creditBalance, ticket: ticket)
            creditCost = intro.creditCost
            suggestions = intro.suggestions
            append(.assistant(intro.bubbles, actions: []))
            phase = .ready
        } catch .cancelled {
        } catch {
            guard isOwnerCurrent else { return }
            phase = .failed(error)
        }
    }

    /// Gửi chữ trong ô nhập.
    public func send() async {
        guard canSend else { return }
        let text = trimmedDraft
        draft = ""
        await ask(text)
    }

    /// Bấm gợi ý: gửi nguyên văn, không đụng chữ đang gõ.
    public func send(suggestion: String) async {
        guard phase == .ready, !isSending else { return }
        await ask(suggestion)
    }

    /// Câu mới → mã mới. Câu trước gửi lỗi thì bỏ khỏi hội thoại (chưa được trả lời).
    private func ask(_ text: String) async {
        if sendError != nil, let failed = question { messages.removeAll { $0.id == failed.row } }
        let row = append(.user(text))
        let new = Question(messageId: makeMessageID(), text: text, row: row)
        question = new
        await deliver(new)
    }

    public func retry() async {
        guard !isSending, sendError != nil, let question else { return }
        await deliver(question)
    }

    /// Sau "hết credit": server không lưu câu đó, gửi lại cùng mã nhận câu trả lời thật.
    public func resend() async {
        guard !isSending, var again = question, let row = again.resendableRow else { return }
        messages.removeAll { $0.id == row }
        again.resendableRow = nil
        question = again
        await deliver(again)
    }

    /// Một câu đang gửi tại một thời điểm: `isSending` đặt ngay trước `await`.
    private func deliver(_ sent: Question) async {
        guard isOwnerCurrent else { return }
        isSending = true
        sendError = nil
        defer { isSending = false }
        let ticket = credit.ticket()
        do throws(AppError) {
            let reply = try await repository.send(messageId: sent.messageId, text: sent.text, context: context)
            // Đăng xuất / đổi user trong lúc chờ: bỏ, không đụng gì nữa.
            guard isOwnerCurrent else { return }
            credit.update(balance: reply.creditBalance, ticket: ticket)
            context = reply.context
            suggestions = reply.suggestions
            let row = append(.assistant(reply.bubbles, actions: reply.actions))
            question?.resendableRow = reply.actions.isEmpty ? nil : row
            typingID = row
            latestAnswerID = row
        } catch .cancelled {
            // Không có câu trả lời: cho thử lại cùng mã.
            sendError = .cancelled
        } catch {
            guard isOwnerCurrent else { return }
            sendError = error
        }
    }

    @discardableResult
    private func append(_ content: ChatbotMessage.Content) -> Int {
        rowCount += 1
        messages.append(ChatbotMessage(id: rowCount, content: content))
        return rowCount
    }

    public func finishedTyping(_ id: Int) {
        if typingID == id { typingID = nil }
    }

    /// Nút hiện được: tính năng đang bật.
    public func visibleActions(_ actions: [ChatbotAction]) -> [ChatbotAction] {
        actions.filter {
            switch $0 {
            case .openQuiz: featureFlags.isEnabled(.quiz)
            case .openTopup: featureFlags.isEnabled(.topup)
            }
        }
    }

    public func openTopup() { router.push(.credit) }

    public func openQuiz() { router.push(.quiz) }

    public func showPokemon(_ id: Int) { router.push(.details(pokemonId: id)) }
}
