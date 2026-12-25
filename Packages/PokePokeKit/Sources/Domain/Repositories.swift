import Core
import Foundation

// Protocol của tầng Data. Cài đặt ở AppData (actor), fake ở TestSupport.
// Mọi lỗi là AppError (typed throws). Luật offline nằm trong repository (offline-first).

public protocol PokemonRepository: Sendable {
    /// GET v1/pokemon?offset&limit=pokemonPageSize → lưu cache → trả trang.
    /// Mất mạng: trả trang từ cache (vị trí liên tục từ offset, `isOffline = true`); cache không có → throw `.noConnection`.
    func page(offset: Int) async throws(AppError) -> PokemonPage
    /// GET v1/pokemon/search?q&limit. 400 `invalid_parameter` → `.notFound`.
    /// Mất mạng: tìm trong cache (tên chứa query, hoặc query là số = id); rỗng → `.notFound`.
    func search(_ query: String) async throws(AppError) -> SearchOutcome
    /// GET v1/pokemon/{id} → lưu cache. Mất mạng: cache (`isOffline = true`), không có → throw `.noConnection`.
    func detail(id: Int) async throws(AppError) -> Snapshot<PokemonDetail>
}

/// Favourite: server là nguồn chuẩn, SwiftData là cache. Logic lạc quan / hoàn tác nằm ở FavouritesStore.
public protocol FavouritesRepository: Sendable {
    /// Cache, mới thêm trước.
    func cached() async throws(AppError) -> [FavouritePokemon]
    /// GET v1/me/favourites → thay cả cache → trả list mới.
    func fetch() async throws(AppError) -> [FavouritePokemon]
    /// PUT v1/me/favourites/{id} rồi ghi cache.
    func add(_ pokemon: PokemonSummary, addedAt: Date) async throws(AppError)
    /// DELETE v1/me/favourites/{id} rồi xóa khỏi cache.
    func remove(pokemonId: Int) async throws(AppError)
    /// Chỉ xóa cache (logout / 401).
    func clearCache() async
}

public protocol AuthRepository: Sendable {
    /// Đọc Keychain đồng bộ (gọi lúc khởi động). nil = chưa đăng nhập.
    func storedSession() -> Session?
    /// Token cho HTTPClient.
    func token() async -> String?
    /// POST v1/auth/google → lưu Keychain. Token Google bị từ chối → `.server(401, "invalid_google_token")`.
    func login(googleIdToken: String) async throws(AppError) -> Session
    /// POST v1/auth/logout. Không đụng dữ liệu cục bộ.
    func logout() async throws(AppError)
    /// Xóa Keychain + token trong bộ nhớ. Lỗi Keychain chỉ ghi log.
    func clearLocal() async
    /// GET v1/me → Session mới (giữ loggedInAt), lưu Keychain.
    func refreshAccount() async throws(AppError) -> Session
    func sessions() async throws(AppError) -> [DeviceSession]
    func revokeSession(id: String) async throws(AppError)
}

public protocol HeartbeatRepository: Sendable {
    func installationId() async -> String
    func lastSent() async -> HeartbeatRecord?
    func send(_ info: HeartbeatDeviceInfo, installationId: String) async throws(AppError)
    func saveLastSent(_ record: HeartbeatRecord) async
}

/// Cờ tính năng (api.md §13). Giá trị là `[key: bật]` đúng như server trả; key lạ giữ nguyên, app bỏ qua.
public protocol FeatureFlagsRepository: Sendable {
    /// GET v1/features (có Bearer nếu đã đăng nhập). Không tự lưu: store quyết định có dùng kết quả không.
    func fetch() async throws(AppError) -> [String: Bool]
    /// Bản đã lưu; chưa có / đọc lỗi → rỗng.
    func cached() -> [String: Bool]
    func save(_ flags: [String: Bool])
    /// Cờ bị ép trên máy (debug tool, chỉ Dev / QA ghi).
    func overrides() -> [String: Bool]
    func saveOverrides(_ flags: [String: Bool])
}

public protocol AppConfigRepository: Sendable {
    /// GET v1/app-config?platform=ios (không gửi token).
    func updateInfo() async throws(AppError) -> AppUpdateInfo
}

/// Credit (api.md §14). Số dư luôn là của server; bản lưu chỉ để hiện khi mất mạng.
public protocol CreditRepository: Sendable {
    /// GET v1/me/credit → số dư.
    func balance() async throws(AppError) -> Int
    /// GET v1/me/credit/entries (mới nhất trước). `cursor` = `nextCursor` của trang trước, nil = trang đầu.
    func entries(cursor: String?) async throws(AppError) -> CreditPage
    /// Số dư đã lưu của đúng `userId`; của user khác hoặc chưa có → nil.
    func savedBalance(userId: String) -> Int?
    func saveBalance(_ balance: Int, userId: String)
    func clearSavedBalance()
}

/// Quiz (api.md §16). Cần đăng nhập và cờ `quiz`.
public protocol QuizRepository: Sendable {
    /// GET v1/quizzes/random: quiz làm dở đứng trước.
    func random() async throws(AppError) -> QuizBatch
    /// POST v1/quizzes/{id}/answer. Gửi lại cùng `optionId` an toàn (không tính thêm lượt / credit).
    func answer(quizId: Int, optionId: Int) async throws(AppError) -> QuizAnswerOutcome
}

/// Hàng chờ sự kiện trên máy và `POST v1/events` (api.md §15).
public protocol EventRepository: Sendable {
    /// Thêm vào cuối hàng; quá `capacity` thì bỏ cái cũ nhất. Lỗi lưu chỉ ghi log.
    func add(_ event: UsageEvent, capacity: Int) async
    /// Cả hàng, cũ nhất trước.
    func pending() async -> [UsageEvent]
    /// false = không xóa được (người gọi phải dừng, không gửi lại ngay).
    func delete(ids: [String]) async -> Bool
    func clear() async
    /// Phần đầu của `events` vừa một lần gửi: tối đa 30 sự kiện và 16 KB.
    func batch(from events: [UsageEvent]) -> [UsageEvent]
    /// `authorized = false`: không kèm Bearer, không refresh, không đăng xuất.
    func send(_ events: [UsageEvent], authorized: Bool) async throws(AppError)
    /// Công tắc "Chia sẻ dữ liệu sử dụng" (mặc định bật).
    func isSharingDisabled() -> Bool
    func setSharingDisabled(_ disabled: Bool)
}

/// Chatbot (api.md §17). Server không lưu hội thoại, máy cũng không.
public protocol ChatRepository: Sendable {
    func intro() async throws(AppError) -> ChatIntro
    /// `messageId`: UUID 36 ký tự của câu hỏi; gửi lại thì dùng đúng mã cũ.
    func send(messageId: String, text: String, context: String) async throws(AppError) -> ChatReply
}

/// Cửa hàng và thanh toán mô phỏng (api.md §19). Cần đăng nhập.
public protocol StoreRepository: Sendable {
    /// GET v1/store.
    func catalog() async throws(AppError) -> StoreCatalog
    /// POST v1/payments. Gửi lại cùng `requestId` trả đúng giao dịch cũ.
    func createPayment(requestId: String, productId: String) async throws(AppError) -> PaymentCheckout
    /// GET v1/payments/{id}. Không có (hoặc của user khác) → `.notFound`.
    func payment(id: String) async throws(AppError) -> Payment
    /// GET v1/me/transactions (mới nhất trước). `cursor` = `nextCursor` của trang trước, nil = trang đầu.
    func transactions(cursor: String?) async throws(AppError) -> TransactionPage
    func savedPendingPayment() -> PendingPayment?
    func savePendingPayment(_ pending: PendingPayment)
    func clearPendingPayment()
}
