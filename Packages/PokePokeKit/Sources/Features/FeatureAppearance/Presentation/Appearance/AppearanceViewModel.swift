import AppearanceDomain
import AuthDomain
import DesignSystem
import FlagDomain
import Foundation
import Navigation
import Observation
import PaymentDomain
import PokemonDomain
import Types

/// Màn chọn avatar, khung, giao diện (docs backend). Bấm một mục là lưu ngay.
@MainActor @Observable
public final class AppearanceViewModel {
    public enum Phase: Equatable {
        case loading
        case loaded
        case failed(AppError)
    }

    public private(set) var isSaving = false
    public var error: AppError?
    /// `403 plan_required` vừa nhận: gói cần có ("monthly" / "yearly" / "").
    public var requiredPlan: String?

    private var loadError: AppError?
    /// Gói đang có; `.some(nil)` = không có; nil = chưa biết.
    private var plan: String??

    private let store: AppearanceStore
    @ObservationIgnored private let appIcon: AppIconStore
    @ObservationIgnored private let payment: any PaymentRepository
    @ObservationIgnored private let pokemon: any PokemonRepository
    @ObservationIgnored private let session: SessionStore
    private let featureFlags: FeatureFlagsStore
    @ObservationIgnored private let router: Router
    /// Màn thuộc về user này; đổi user thì mọi kết quả tới sau bị bỏ.
    @ObservationIgnored private let owner: String?

    public init(
        store: AppearanceStore, appIcon: AppIconStore, payment: any PaymentRepository, pokemon: any PokemonRepository,
        session: SessionStore,
        featureFlags: FeatureFlagsStore, router: Router
    ) {
        self.store = store
        self.appIcon = appIcon
        self.payment = payment
        self.pokemon = pokemon
        self.session = session
        self.featureFlags = featureFlags
        self.router = router
        owner = session.session?.userId
    }

    private var isOwnerCurrent: Bool { session.session?.userId == owner }

    /// Có bản lưu thì hiện ngay, kể cả lúc tải lại lỗi.
    public var phase: Phase {
        if store.appearance != nil { return .loaded }
        return loadError.map(Phase.failed) ?? .loading
    }

    public var name: String { session.session?.displayName ?? "" }
    public var avatarImageURL: URL? { store.avatarImageURL }
    public var frame: AvatarFrame? { AvatarFrame(id: store.frameId) }
    public var avatarPokemonId: Int? { store.appearance?.effective.avatarPokemonId }
    /// Cờ `subscription` tắt: mục khóa chỉ ghi gói cần có, không dẫn đi đâu.
    public var canOpenSubscription: Bool { featureFlags.isEnabled(.subscription) }

    var frameChoices: [AppearanceChoice] {
        guard let appearance = store.appearance else { return [] }
        return AppearanceChoice.list(
            options: appearance.frames, known: { AvatarFrame(id: $0) != nil }, current: appearance.effective.frameId,
            saved: appearance.selected.frameId, plan: plan)
    }

    var themeChoices: [AppearanceChoice] {
        guard let appearance = store.appearance else { return [] }
        return AppearanceChoice.list(
            options: appearance.themes, known: { PokeTheme(id: $0).kind != .standard },
            current: appearance.effective.themeId, saved: appearance.selected.themeId, plan: plan)
    }

    /// Rỗng khi máy không đổi được icon → ẩn cả section.
    var iconChoices: [AppearanceChoice] {
        guard appIcon.isSupported, let appearance = store.appearance else { return [] }
        return AppearanceChoice.list(
            options: appearance.icons, known: { AppIcon(rawValue: $0) != nil }, current: appearance.effective.iconId,
            saved: appearance.selected.iconId, plan: plan)
    }

    /// `.task` của màn (cả khi quay lại từ màn gói), Retry, kéo để làm mới.
    public func load() async {
        loadError = nil
        async let failure = store.refresh()
        await loadPlan()
        let error = await failure
        if isOwnerCurrent { loadError = error }
    }

    private func loadPlan() async {
        do throws(AppError) {
            let subscription = try await payment.subscription()
            guard isOwnerCurrent else { return }
            let active = subscription.flatMap { [.active, .canceled, .pastDue].contains($0.status) ? $0 : nil }
            plan = .some(active?.planId)
        } catch {
            // Chưa biết gói: không khóa gì, server trả `plan_required` nếu thiếu.
        }
    }

    func selectFrame(_ choice: AppearanceChoice) async {
        await select(choice) { $0.frameId = choice.itemId }
    }

    func selectTheme(_ choice: AppearanceChoice) async {
        await select(choice) { $0.themeId = choice.itemId }
    }

    private func select(_ choice: AppearanceChoice, change: (inout AppearanceSelection) -> Void) async {
        // Bấm mục đang dùng: không gửi, không làm mất lựa chọn đang chờ gói.
        guard !choice.isCurrent else { return }
        if choice.lockedPlan != nil { return openSubscription() }
        await save(change)
    }

    func selectIcon(_ choice: AppearanceChoice) async {
        // Mục đang hưởng mà máy chưa đổi được: bấm lại là thử lại.
        if choice.isCurrent { return await appIcon.retry() }
        await select(choice) { $0.iconId = choice.itemId }
    }

    /// Avatar miễn phí; nil = chữ cái đầu.
    public func selectAvatar(_ pokemonId: Int?) async {
        guard pokemonId != avatarPokemonId else { return }
        await save { $0.avatarPokemonId = pokemonId }
    }

    /// Gửi `selected` với đúng một field đổi: field khác (kể cả `iconId`, id lạ) giữ nguyên.
    private func save(_ change: (inout AppearanceSelection) -> Void) async {
        guard !isSaving, var selection = store.appearance?.selected else { return }
        change(&selection)
        isSaving = true
        defer { isSaving = false }
        do throws(AppError) {
            let outcome = try await store.save(selection)
            guard isOwnerCurrent, case .planRequired(let required) = outcome else { return }
            requiredPlan = required ?? ""
            await load()  // gói trên màn đã cũ
        } catch .cancelled {
            // Cờ vừa tắt: HTTPClient đã báo FeatureFlagsStore, app tự rời màn.
        } catch .server(status: 403, code: "feature_disabled") {
        } catch {
            if isOwnerCurrent { self.error = error }
        }
    }

    public func openSubscription() {
        guard canOpenSubscription else { return }
        router.push(.subscription)
    }

    public func makeAvatarPickerViewModel() -> AvatarPickerViewModel { AvatarPickerViewModel(repository: pokemon) }
}
