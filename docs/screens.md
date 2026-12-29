# Màn hình

> Hành vi bám app Android nhưng theo cách iOS (plan.md §3.1). **Tài liệu này là nguồn chuẩn cho iOS** — không cần đọc bản Android. Kiểu dùng chung: [contracts.md](contracts.md). Điều hướng: [navigation.md](navigation.md). Key chuỗi trong bảng đều có trong `Localizable.xcstrings` (en + vi).

## 0. Quy ước cho mỗi màn

> **I31a:** khối code các màn dưới đây viết view con và `#Preview` chung một file cho dễ đọc; trong repo chúng tách như cây dưới.

```
Packages/PokePokeKit/Sources/Features/Feature<X>/
  <Screen>ViewModel.swift   ← @MainActor @Observable final class: thuộc tính + hàm, init nhận repository / store / Router
  <Screen>View.swift        ← View nhận ViewModel, kèm helper private nhỏ. Màn được push: `@State private var viewModel`
                              gán trong `init(viewModel:)`; tab gốc (ViewModel do AppContainer giữ): `@Bindable var viewModel`
  <Screen>Previews.swift    ← #Preview và dữ liệu mẫu của màn
  Components/<ViewCon>.swift ← view con stateless, mỗi file một view (I31a)
Packages/PokePokeKit/Tests/Features/Feature<X>Tests/<Screen>ViewModelTests.swift
```

- Mẫu đầy đủ, **đã chạy thử**: Onboarding (§2), Login (§3), Home (§4). Màn khác viết **giống hệt cách** của Home.
- Màn được push (I31f): `AppContainer+ViewModels` có `make<X>ViewModel()`, `RootView.destination` viết `<X>View(viewModel: container.make<X>ViewModel())`; không có wrapper. Khối code cũ dùng `@Bindable` không viết lại.
- ViewModel: dữ liệu `public private(set) var`; thứ View bind / đóng alert `public var` (`query`, `error`). Trạng thái màn là enum nhỏ (`Phase`) thay vì nhiều Bool. Lỗi một lần → `public var error: AppError?` + `.errorAlert($viewModel.error)`.
- View: `.task { await viewModel.loadIfNeeded() }` tải lần đầu; nút gọi `Task { await viewModel.x() }`; `.refreshable { await viewModel.refresh() }`.
- Test: `@MainActor struct XxxViewModelTests`, fake ở `TestSupport` (contracts.md §8.2), `Router(isLoggedIn: { true }, isOnboardingCompleted: { true })`. Mỗi gạch đầu dòng logic dưới đây là ít nhất một `@Test`.
- Import: model / protocol repository ở `PokemonDomain` (Pokémon); store dùng chung ở `<X>Domain` của feature (từ I31e; `SessionStore` ở `AuthDomain`, `FavouritesStore` ở `FavouriteDomain`) → ViewModel / test nhận store thì thêm `import <X>Domain` (khối code cũ ghi `import AppState`: tên trước I31c). Model của quiz / chatbot ở `QuizDomain` / `ChatbotDomain`.
- `accessibilityIdentifier` ghi trong từng màn là bắt buộc (UI test dùng).
- Màn dạng form (Login, Me, Sessions) dùng `List` / `Form` chuẩn, tự đẹp trên iPad; nội dung tự vẽ giới hạn `.frame(maxWidth: 600)`.

## 1. Khung app — `AppShell` (I06)

- `RootView` theo navigation.md §5. Tab: Home (`home_tab`, `house`), Explore (`explore_tab`, `sparkles`, chỉ khi có thẻ, §8), Favourite (`favourite_tab`, `heart`), Me (`me_tab`, `person`); `accessibilityIdentifier` `tab_home`, `tab_explore`, `tab_favourite`, `tab_me`; `.tint(PokeColor.primary)` trên `TabView` (I06).
- Launch screen: `UILaunchScreen` rỗng — không splash riêng.

### 1.1. Cổng phiên bản (I21, api.md §12)

- **Bắt buộc cập nhật** (bản < `minVersion` hoặc có `426 update_required`): màn chiếm toàn app (tab, sheet, cover đều bị gỡ), không đóng được: icon, "Vui lòng cập nhật", mô tả; nút "Cập nhật" mở `updateUrl`, không có URL thì không có nút. Session và dữ liệu giữ nguyên.
- **Có bản mới** (bản < `latestVersion`): dải phía trên tab: chữ, nút "Cập nhật" (nếu có URL), nút ✕ đóng tới lần mở app sau.

## 2. Onboarding — `FeatureOnboarding` (I06, đã chạy thử)

`fullScreenCover` khi `!settings.onboardingCompleted`. 3 trang (icon / title / body): `PokeballIcon` (tạm `circle.circle` trước I03) / `onboarding_page1_*`; `magnifyingglass` / `onboarding_page2_*`; `heart.fill` / `onboarding_page3_*`. Nút `onboarding_skip` (ẩn ở trang cuối, id `onboarding_skip`), `onboarding_next` / trang cuối `onboarding_get_started` (id `onboarding_next`).

```swift
// FeatureOnboarding/OnboardingViewModel.swift
import Core
import Navigation
import Observation

@MainActor @Observable
public final class OnboardingViewModel {
    public static let pageCount = 3
    public var page = 0                       // TabView(.page) bind trực tiếp
    public var isLastPage: Bool { page == Self.pageCount - 1 }

    @ObservationIgnored private let settings: AppSettings
    @ObservationIgnored private let router: Router

    public init(settings: AppSettings, router: Router) {
        self.settings = settings
        self.router = router
    }

    /// Nút Next: trang cuối → xong.
    public func next() {
        if isLastPage { finish() } else { page += 1 }
    }

    /// Nút Skip / Get started. RootView đóng cover khi `onboardingCompleted` thành true.
    public func finish() {
        guard !settings.onboardingCompleted else { return }
        settings.onboardingCompleted = true
        router.onboardingFinished()
    }
}
```

```swift
// FeatureOnboarding/OnboardingView.swift
import DesignSystem
import Localization
import SwiftUI

public struct OnboardingView: View {
    @Bindable var viewModel: OnboardingViewModel

    public init(viewModel: OnboardingViewModel) { self.viewModel = viewModel }

    public var body: some View {
        VStack(spacing: 16) {
            HStack {
                Spacer()
                Button(L10n.string("onboarding_skip")) { viewModel.finish() }
                    .opacity(viewModel.isLastPage ? 0 : 1)
                    .accessibilityIdentifier("onboarding_skip")
            }
            TabView(selection: $viewModel.page) {
                ForEach(OnboardingPage.all.indices, id: \.self) { index in
                    OnboardingPageView(page: OnboardingPage.all[index]).tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .always))
            Button(L10n.string(viewModel.isLastPage ? "onboarding_get_started" : "onboarding_next")) { viewModel.next() }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .accessibilityIdentifier("onboarding_next")
        }
        .padding()
    }
}

struct OnboardingPage {
    let icon: String
    let titleKey: String
    let bodyKey: String

    static let all = [
        OnboardingPage(icon: "circle.circle", titleKey: "onboarding_page1_title", bodyKey: "onboarding_page1_body"),
        OnboardingPage(icon: "magnifyingglass", titleKey: "onboarding_page2_title", bodyKey: "onboarding_page2_body"),
        OnboardingPage(icon: "heart.fill", titleKey: "onboarding_page3_title", bodyKey: "onboarding_page3_body"),
    ]
}

/// View con không có ViewModel → preview được với dữ liệu tĩnh.
struct OnboardingPageView: View {
    let page: OnboardingPage

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: page.icon).font(.system(size: 80)).foregroundStyle(.tint)
            Text(L10n.string(page.titleKey)).font(.title.bold()).multilineTextAlignment(.center)
            Text(L10n.string(page.bodyKey)).multilineTextAlignment(.center).foregroundStyle(.secondary)
        }
        .padding()
    }
}

#Preview("Page") { OnboardingPageView(page: OnboardingPage.all[0]) }
```

```swift
// Tests/FeatureOnboardingTests/OnboardingViewModelTests.swift
import Core
import Navigation
import Testing
@testable import FeatureOnboarding

@Test("next walks the pages, last page finishes and opens the waiting deeplink")
func finish() {
    let settings = AppSettings(store: InMemoryKeyValueStore())
    let router = Router(isLoggedIn: { true }, isOnboardingCompleted: { settings.onboardingCompleted })
    router.open(.init(tab: .me))                 // tới trước khi xong onboarding → chờ
    let viewModel = OnboardingViewModel(settings: settings, router: router)
    viewModel.next()
    viewModel.next()
    #expect(viewModel.isLastPage)
    #expect(!settings.onboardingCompleted)
    viewModel.next()
    #expect(settings.onboardingCompleted)
    #expect(router.selectedTab == .me)
}
```

UI test (`UITests/LaunchTests.swift`, đã chạy thử):

```swift
import XCTest

final class OnboardingUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    @MainActor
    func testOnboardingOnlyOnFirstLaunch() {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-reset", "-AppleLanguages", "(en)"]
        app.launch()
        XCTAssertTrue(app.buttons["onboarding_skip"].waitForExistence(timeout: 10))
        app.buttons["onboarding_skip"].tap()
        XCTAssertTrue(app.navigationBars["Home"].waitForExistence(timeout: 10))

        app.terminate()
        app.launchArguments = ["-AppleLanguages", "(en)"]
        app.launch()
        XCTAssertTrue(app.navigationBars["Home"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["onboarding_skip"].exists)
    }
}
```

## 3. Login — `FeatureAuth` (I06, đã chạy thử; Google thật ở I11)

Sheet. Nút đóng `xmark` (id `auth_close`), `PokeballIcon` 72pt, `auth_title`, `auth_subtitle`, nút `auth_continue_with_google` (id `auth_google`, xoay khi đang đăng nhập). Google huỷ → im lặng; SDK lỗi / chưa cấu hình → alert `auth_google_failed`; backend từ chối → `.errorAlert` (text `error_invalid_google_token_*`). Thành công → `router.loginSucceeded()`.

```swift
// FeatureAuth/GoogleSignInProviding.swift
import Foundation

/// Lấy Google ID token. App target cài đặt bằng GoogleSignIn SDK (contracts.md §10.2); test dùng fake.
public protocol GoogleSignInProviding: Sendable {
    @MainActor func idToken() async -> GoogleIdTokenResult
    /// URL callback của Google (mở lại app sau khi đăng nhập trên web). true = đã xử lý, không phải deeplink.
    @MainActor func handle(_ url: URL) -> Bool
}

public enum GoogleIdTokenResult: Equatable, Sendable {
    case token(String)
    case cancelled         // người dùng đóng màn Google: không báo lỗi
    case failed            // chưa cấu hình client ID, lỗi SDK, không có token
}
```

```swift
// FeatureAuth/LoginViewModel.swift
import AppState
import Core
import PokemonDomain
import Navigation
import Observation

@MainActor @Observable
public final class LoginViewModel {
    public private(set) var isSigningIn = false
    /// Lỗi backend (vd. token Google bị từ chối có text riêng `error_invalid_google_token_*`).
    public var error: AppError?
    /// Google SDK thất bại → alert `auth_google_failed`.
    public var googleFailed = false

    @ObservationIgnored private let session: SessionStore
    @ObservationIgnored private let google: any GoogleSignInProviding
    @ObservationIgnored private let router: Router

    public init(session: SessionStore, google: any GoogleSignInProviding, router: Router) {
        self.session = session
        self.google = google
        self.router = router
    }

    public func signInWithGoogle() async {
        guard !isSigningIn else { return }
        isSigningIn = true
        defer { isSigningIn = false }
        switch await google.idToken() {
        case .cancelled:
            return
        case .failed:
            googleFailed = true
        case .token(let token):
            do throws(AppError) {
                try await session.login(googleIdToken: token)
                router.loginSucceeded()          // đóng sheet, mở màn đang chờ (nếu có)
            } catch .cancelled {
            } catch {
                self.error = error
            }
        }
    }

    public func close() { router.loginDismissed() }
}
```

```swift
// FeatureAuth/LoginView.swift
import DesignSystem
import Localization
import SwiftUI

/// Nội dung sheet Login (RootView `.sheet(isPresented: $router.isLoginPresented)`).
public struct LoginView: View {
    @Bindable var viewModel: LoginViewModel

    public init(viewModel: LoginViewModel) { self.viewModel = viewModel }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Spacer()
                Image(systemName: "circle.circle").font(.system(size: 72)).foregroundStyle(.tint)
                Text(L10n.string("auth_title")).font(.title.bold()).multilineTextAlignment(.center)
                Text(L10n.string("auth_subtitle")).multilineTextAlignment(.center).foregroundStyle(.secondary)
                Spacer()
                Button {
                    Task { await viewModel.signInWithGoogle() }
                } label: {
                    if viewModel.isSigningIn {
                        ProgressView().frame(maxWidth: .infinity)
                    } else {
                        Text(L10n.string("auth_continue_with_google")).frame(maxWidth: .infinity)
                    }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(viewModel.isSigningIn)
                .accessibilityIdentifier("auth_google")
            }
            .padding()
            .frame(maxWidth: 480)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { viewModel.close() } label: { Image(systemName: "xmark") }
                        .accessibilityLabel(L10n.string("auth_close"))
                        .accessibilityIdentifier("auth_close")
                }
            }
        }
        .errorAlert($viewModel.error)
        .alert(L10n.string("auth_google_failed"), isPresented: $viewModel.googleFailed) {
            Button(L10n.string("designsystem_ok"), role: .cancel) {}
        }
    }
}
```

```swift
// Tests/FeatureAuthTests/LoginViewModelTests.swift
import AppState
import Foundation
import Core
import PokemonDomain
import Navigation
import Testing
import TestSupport
@testable import FeatureAuth

struct FakeGoogle: GoogleSignInProviding {
    let result: GoogleIdTokenResult
    func idToken() async -> GoogleIdTokenResult { result }
    func handle(_ url: URL) -> Bool { false }
}

@MainActor
struct LoginViewModelTests {
    let auth = FakeAuthRepository()
    var session: SessionStore { SessionStore(auth: auth, favourites: FavouritesStore(repository: FakeFavouritesRepository())) }

    @Test("success opens the waiting destination")
    func success() async {
        auth.loginResult = .success(Fixtures.session())
        let session = session
        let router = Router(isLoggedIn: { session.isLoggedIn }, isOnboardingCompleted: { true })
        router.show(.details(pokemonId: 25), in: .home)
        let viewModel = LoginViewModel(session: session, google: FakeGoogle(result: .token("g")), router: router)
        await viewModel.signInWithGoogle()
        #expect(!router.isLoginPresented)
        #expect(router.homePath == [.details(pokemonId: 25)])
    }

    @Test("cancel is silent, SDK failure and backend rejection show alerts")
    func failures() async {
        let router = Router(isLoggedIn: { false }, isOnboardingCompleted: { true })
        let cancelled = LoginViewModel(session: session, google: FakeGoogle(result: .cancelled), router: router)
        await cancelled.signInWithGoogle()
        #expect(!cancelled.googleFailed && cancelled.error == nil)

        let failed = LoginViewModel(session: session, google: FakeGoogle(result: .failed), router: router)
        await failed.signInWithGoogle()
        #expect(failed.googleFailed)

        auth.loginResult = .failure(.server(status: 401, code: "invalid_google_token"))
        let rejected = LoginViewModel(session: session, google: FakeGoogle(result: .token("g")), router: router)
        await rejected.signInWithGoogle()
        #expect(rejected.error == .server(status: 401, code: "invalid_google_token"))
        #expect(!rejected.isSigningIn)
    }
}
```

## 4. Home — `FeatureHome` (I06, đã chạy thử)

Lưới Pokémon phân trang 20, kéo để làm mới, tìm bằng `.searchable` (gõ xong bấm Search), offline banner. ViewModel giữ trong `AppContainer.home`. Card id `pokemon_card_<id>`. Tải trang sau khi card thuộc 6 item cuối hiện ra. Làm mới lỗi → alert, list giữ nguyên. Search: `.results` / `.notFound(query)` (`home_search_not_found`) / `.failed` (ErrorView + Retry); xóa hết chữ → quay lại list.

```swift
// FeatureHome/HomeViewModel.swift
import Core
import PokemonDomain
import Navigation
import Observation

@MainActor @Observable
public final class HomeViewModel {
    public enum Phase: Equatable { case loading, loaded, failed(AppError) }
    public enum SearchState: Equatable {
        case idle                                          // không tìm: hiện list
        case searching
        case results([PokemonSummary], isOffline: Bool)
        case notFound(query: String)
        case failed(AppError)
    }

    public private(set) var items: [PokemonSummary] = []
    public private(set) var phase: Phase = .loading
    public private(set) var isOffline = false
    public private(set) var isLoadingMore = false
    public private(set) var loadMoreError: AppError?
    public private(set) var endReached = false
    public private(set) var search: SearchState = .idle
    /// Bind với `.searchable`. Xóa hết chữ → quay lại list.
    public var query = "" {
        didSet { if query.trimmingCharacters(in: .whitespaces).isEmpty { search = .idle } }
    }
    /// Lỗi một lần (làm mới thất bại) → `.errorAlert`.
    public var error: AppError?

    @ObservationIgnored private let repository: any PokemonRepository
    @ObservationIgnored private let router: Router

    public init(repository: any PokemonRepository, router: Router) {
        self.repository = repository
        self.router = router
    }

    /// `.task` của view: chỉ tải lần đầu (quay lại tab không tải lại).
    public func loadIfNeeded() async {
        guard phase != .loaded, items.isEmpty else { return }
        await reload()
    }

    /// Tải lại từ đầu (lần đầu, nút Retry khi lỗi).
    public func reload() async {
        phase = .loading
        do throws(AppError) {
            apply(try await repository.page(offset: 0), replacing: true)
            phase = .loaded
        } catch .cancelled {
            // rời màn khi đang tải: lần sau .task gọi lại
        } catch {
            phase = .failed(error)
        }
    }

    /// Kéo để làm mới: lỗi → alert, list giữ nguyên.
    public func refresh() async {
        do throws(AppError) {
            apply(try await repository.page(offset: 0), replacing: true)
            phase = .loaded
        } catch .cancelled {
        } catch {
            self.error = error
        }
    }

    /// Gọi khi một card hiện ra (`.onAppear`): gần cuối list (6 item cuối) → tải trang sau.
    public func itemAppeared(_ item: PokemonSummary) async {
        guard phase == .loaded, !isLoadingMore, !endReached, loadMoreError == nil,
              let index = items.firstIndex(where: { $0.id == item.id }), index >= items.count - 6 else { return }
        await loadNextPage()
    }

    public func retryLoadMore() async {
        loadMoreError = nil
        await loadNextPage()
    }

    public func submitSearch() async {
        let text = query.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { search = .idle; return }
        search = .searching
        do throws(AppError) {
            switch try await repository.search(text) {
            case .found(let results, let offline): search = .results(results, isOffline: offline)
            case .notFound: search = .notFound(query: text)
            }
        } catch .cancelled {
            search = .idle
        } catch {
            search = .failed(error)
        }
    }

    public func open(_ pokemon: PokemonSummary) {
        router.show(.details(pokemonId: pokemon.id), in: .home)
    }

    private func loadNextPage() async {
        isLoadingMore = true
        defer { isLoadingMore = false }
        do throws(AppError) {
            apply(try await repository.page(offset: items.count), replacing: false)
        } catch .cancelled {
        } catch {
            loadMoreError = error
        }
    }

    private func apply(_ page: PokemonPage, replacing: Bool) {
        if replacing {
            items = page.items
        } else {
            let known = Set(items.map(\.id))
            items += page.items.filter { !known.contains($0.id) }
        }
        isOffline = page.isOffline
        endReached = page.endReached
    }
}
```

```swift
// FeatureHome/HomeView.swift
import DesignSystem
import PokemonDomain
import Localization
import SwiftUI

public struct HomeView: View {
    @Bindable var viewModel: HomeViewModel

    public init(viewModel: HomeViewModel) { self.viewModel = viewModel }

    public var body: some View {
        content
            .navigationTitle(L10n.string("home_tab"))
            .searchable(text: $viewModel.query, prompt: L10n.string("home_search_hint"))
            .onSubmit(of: .search) { Task { await viewModel.submitSearch() } }
            .task { await viewModel.loadIfNeeded() }
            .errorAlert($viewModel.error)
    }

    @ViewBuilder private var content: some View {
        switch viewModel.search {
        case .idle:
            list
        case .searching:
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        case .results(let results, let offline):
            ScrollView {
                if offline { OfflineBanner().padding(.horizontal) }
                PokemonGrid(items: results, onSelect: viewModel.open)
            }
        case .notFound(let query):
            ContentUnavailableView(L10n.string("home_search_not_found", query), systemImage: "magnifyingglass")
        case .failed(let error):
            ErrorView(error: error) { Task { await viewModel.submitSearch() } }
        }
    }

    @ViewBuilder private var list: some View {
        switch viewModel.phase {
        case .loading where viewModel.items.isEmpty:
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let error) where viewModel.items.isEmpty:
            ErrorView(error: error) { Task { await viewModel.reload() } }
        default:
            ScrollView {
                if viewModel.isOffline { OfflineBanner().padding(.horizontal) }
                PokemonGrid(items: viewModel.items, onSelect: viewModel.open) { item in
                    Task { await viewModel.itemAppeared(item) }
                }
                LoadMoreFooter(isLoading: viewModel.isLoadingMore, error: viewModel.loadMoreError) {
                    Task { await viewModel.retryLoadMore() }
                }
            }
            .refreshable { await viewModel.refresh() }
        }
    }
}

/// Lưới card, không biết ViewModel → preview được.
struct PokemonGrid: View {
    let items: [PokemonSummary]
    let onSelect: (PokemonSummary) -> Void
    var onAppear: (PokemonSummary) -> Void = { _ in }

    var body: some View {
        LazyVGrid(columns: pokemonGridColumns, spacing: 12) {
            ForEach(items, id: \.id) { item in
                Button { onSelect(item) } label: {
                    PokemonCard(title: PokemonFormat.displayName(item.name), overline: PokemonFormat.displayId(item.id),
                                imageURL: item.thumbnailURL)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("pokemon_card_\(item.id)")
                .onAppear { onAppear(item) }
            }
        }
        .padding()
    }
}

#Preview("Grid") {
    PokemonGrid(items: (1...6).map {
        PokemonSummary(id: $0, name: "pokemon-\($0)",
                       imageURL: URL(fileURLWithPath: "/"),
                       thumbnailURL: URL(string: "https://dev.pokepoke-khang.duckdns.org/images/thumb/\($0).png") ?? URL(fileURLWithPath: "/"))
    }, onSelect: { _ in })
}
```

```swift
// Tests/FeatureHomeTests/HomeViewModelTests.swift
import Core
import PokemonDomain
import Navigation
import Testing
import TestSupport
@testable import FeatureHome

@MainActor
struct HomeViewModelTests {
    let repository = FakePokemonRepository()
    let router = Router(isLoggedIn: { true }, isOnboardingCompleted: { true })

    func page(_ ids: ClosedRange<Int>, end: Bool = false, offline: Bool = false) -> Result<PokemonPage, AppError> {
        .success(PokemonPage(items: Fixtures.summaries(ids), isOffline: offline, endReached: end))
    }

    @Test("first load, error then retry")
    func firstLoad() async {
        let viewModel = HomeViewModel(repository: repository, router: router)
        repository.pages[0] = .failure(.noConnection)
        await viewModel.loadIfNeeded()
        #expect(viewModel.phase == .failed(.noConnection))
        repository.pages[0] = page(1...20)
        await viewModel.reload()
        #expect(viewModel.phase == .loaded)
        #expect(viewModel.items.count == 20)
        await viewModel.loadIfNeeded()
        #expect(repository.pageCalls == [0, 0])          // đã có dữ liệu: không tải lại
    }

    @Test("reaching the last items loads the next page once, until the end")
    func loadMore() async throws {
        let viewModel = HomeViewModel(repository: repository, router: router)
        repository.pages[0] = page(1...20)
        repository.pages[20] = page(21...25, end: true)
        await viewModel.loadIfNeeded()
        await viewModel.itemAppeared(Fixtures.summary(5))          // chưa gần cuối
        #expect(repository.pageCalls == [0])
        await viewModel.itemAppeared(Fixtures.summary(16))
        #expect(viewModel.items.count == 25)
        #expect(viewModel.endReached)
        await viewModel.itemAppeared(Fixtures.summary(25))
        #expect(repository.pageCalls == [0, 20])
    }

    @Test("load more error shows retry")
    func loadMoreError() async {
        let viewModel = HomeViewModel(repository: repository, router: router)
        repository.pages[0] = page(1...20)
        repository.pages[20] = .failure(.noConnection)
        await viewModel.loadIfNeeded()
        await viewModel.itemAppeared(Fixtures.summary(20))
        #expect(viewModel.loadMoreError == .noConnection)
        repository.pages[20] = page(21...22, end: true)
        await viewModel.retryLoadMore()
        #expect(viewModel.items.count == 22)
        #expect(viewModel.loadMoreError == nil)
    }

    @Test("refresh failure keeps the list and raises an alert")
    func refreshFails() async {
        let viewModel = HomeViewModel(repository: repository, router: router)
        repository.pages[0] = page(1...20)
        await viewModel.loadIfNeeded()
        repository.pages[0] = .failure(.server(status: 503, code: "upstream_unavailable"))
        await viewModel.refresh()
        #expect(viewModel.items.count == 20)
        #expect(viewModel.error == .server(status: 503, code: "upstream_unavailable"))
    }

    @Test("search found, not found, and clearing the query")
    func search() async {
        let viewModel = HomeViewModel(repository: repository, router: router)
        viewModel.query = " pika "
        repository.searchResult = .success(.found([Fixtures.summary(25)], isOffline: false))
        await viewModel.submitSearch()
        #expect(viewModel.search == .results([Fixtures.summary(25)], isOffline: false))
        #expect(repository.searchCalls == ["pika"])
        repository.searchResult = .success(.notFound)
        await viewModel.submitSearch()
        #expect(viewModel.search == .notFound(query: "pika"))
        viewModel.query = ""
        #expect(viewModel.search == .idle)
    }

    @Test("opening a Pokémon shows details in the home tab")
    func open() {
        let viewModel = HomeViewModel(repository: repository, router: router)
        viewModel.open(Fixtures.summary(25))
        #expect(router.homePath == [.details(pokemonId: 25)])
    }
}
```

## 5. Details — `FeatureDetails` (I07; nút tim ở I08)

`Route.details(pokemonId:)`, ViewModel tạo mới mỗi lần (`AppContainer.makeDetailsViewModel(pokemonId:)`).

```swift
@MainActor @Observable
public final class DetailsViewModel {
    public enum Phase: Equatable { case loading, loaded(PokemonDetail), failed(AppError) }
    public private(set) var phase: Phase = .loading
    public private(set) var isOffline = false
    public private(set) var isTogglingFavourite = false
    public var error: AppError?                       // toggle lỗi → alert
    public var toast: String?                         // "Đã thêm / bỏ yêu thích" → hiện 2 giây (xem dưới)
    public let pokemonId: Int
    public init(pokemonId: Int, repository: any PokemonRepository, favourites: FavouritesStore?, router: Router)
    public var isFavourite: Bool                      // favourites?.isFavourite(pokemonId) ?? false (tính, không lưu)
    public var showsFavouriteButton: Bool             // favourites != nil
    public func loadIfNeeded() async                  // chỉ khi .loading và chưa tải
    public func reload() async                        // Retry
    public func toggleFavourite() async
    public func openEvolution(_ pokemonId: Int)
}
```

- `loadIfNeeded` / `reload`: `phase = .loading` → `repository.detail(id:)` → `.loaded(snapshot.value)`, `isOffline = snapshot.isOffline`; `.cancelled` bỏ qua; lỗi → `.failed(error)`.
- `toggleFavourite` (chỉ khi `.loaded`, bỏ qua nếu đang toggle): `try await favourites.toggle(detail.summary)` → `true` → `toast = details_added_favourite`, `false` → `details_removed_favourite`; lỗi → `error` (409 `favourite_limit_reached` có text riêng). I07 truyền `favourites: nil` (ẩn nút); I08 truyền store thật.
- `openEvolution(id)`: `id == pokemonId` → bỏ qua; khác → `router.push(.details(pokemonId: id))`.
- Toast: view hiện `Text(toast)` dạng capsule ở đáy (`.overlay(alignment: .bottom)`, `.transition(.move(edge: .bottom))`), `.task(id: toast) { try? await Task.sleep(for: .seconds(2)); viewModel.toast = nil }`, id `details_toast`. Có `.sensoryFeedback(.success, trigger: viewModel.isFavourite)`.

Layout (`.navigationTitle(displayName)`, `.navigationBarTitleDisplayMode(.inline)`):

- Toolbar: nút `heart.fill` / `heart` (`accessibilityLabel` `details_remove_favourite` / `details_add_favourite`, id `details_favourite`).
- `.loading` → `ProgressView`; `.failed` → `ErrorView(retry)`; `.loaded` → `ScrollView` (`OfflineBanner` đầu nếu offline):
  1. **Header**: nền màu type đầu tiên opacity 0.2, bo góc dưới 28; `RemoteImage(imageURL, size: 220)`; `displayId` (`.subheadline`, `.secondary`); tên (`.title.bold()`); hàng `TypeChip` mỗi type: text `details_type_<rawValue>`, nền màu type, chữ trắng / đen theo `prefersWhiteText`.
  2. **About** (`details_section_about`): 3 cột — `details_height` + `details_height_value` (`Double(dm) / 10`), `details_weight` + `details_weight_value` (`hg / 10`), `details_base_exp` + số hoặc `details_value_none`.
  3. **Abilities** (`details_section_abilities`): mỗi dòng `PokemonFormat.displayName(name)`; ẩn → thêm `TypeChip(details_hidden_ability)` màu `.secondary`.
  4. **Base stats** (`details_section_stats`): nhãn `details_stat_<key>` (key `hp`, `attack`, `defense`, `special_attack`, `special_defense`, `speed`, `unknown` — gạch dưới trong key chuỗi, gạch ngang trong `StatType.rawValue`), giá trị, `ProgressView(value: min(Double(v), 255), total: 255)`.
  5. **Evolution** (`details_section_evolution`): cây đệ quy — mỗi stage là nút nhỏ (`RemoteImage(thumbnailURL, size: 64)` + tên), stage đang xem viền `.tint` 2pt; con nối bằng `arrow.right` + text điều kiện; nhiều nhánh xếp dọc. Bấm → `openEvolution`. Chỉ có gốc → `details_no_evolution`. Điều kiện: `levelUp` + `minLevel` → `details_evo_level`(%ld); `useItem` + `item` → `details_evo_item`(%@ = `displayName(item)`); `trade` → `details_evo_trade`; còn lại → `details_evo_other`. Viết hàm thuần `evolutionText(_ c: EvolutionCondition) -> String` (có test).
- Rộng (`horizontalSizeClass == .regular`): About / Abilities / Stats trong `ViewThatFits` hoặc `Grid` 2 cột dưới header.
- Màu type: `FeatureDetails/TypeColors.swift` (contracts.md §3.2).

Test: tải thành công / offline / lỗi / retry; `.cancelled` không thành lỗi; toggle thêm / bỏ → toast; lỗi 409 → error; openEvolution cùng id bỏ qua, khác id push; `evolutionText` mỗi nhánh; text height / weight.

## 6. Favourite — `FeatureFavourite` (I08)

Tab `.favourite`, `.navigationTitle(favourite_title)`. ViewModel giữ trong `AppContainer.favourite`.

```swift
@MainActor @Observable
public final class FavouriteViewModel {
    public enum Content: Equatable { case loggedOut, loading, empty, items([PokemonSummary]), failed(AppError) }
    public var content: Content { get }              // TÍNH từ session + favourites (không lưu)
    public var isOffline: Bool { get }               // favourites.syncState == .failed(.noConnection) && có item
    public var error: AppError?                       // xóa lỗi → alert
    public init(session: SessionStore, favourites: FavouritesStore, router: Router)
    public func refresh() async                       // = favourites.sync()
    public func remove(_ pokemon: PokemonSummary) async
    public func login()                               // router.presentLogin()
    public func open(_ pokemon: PokemonSummary)       // router.show(.details(pokemonId:), in: .favourite)
}
```

- `content`: chưa đăng nhập → `.loggedOut`; có item → `.items(favourites.items.map(\.pokemon))` (lỗi sync khi có item: vẫn hiện item, `isOffline` hoặc bỏ qua); rỗng + `syncState` `.idle` / `.syncing` → `.loading`; rỗng + `.failed(e)` → `.failed(e)`; rỗng + `.synced` → `.empty`.
- Không tự sync khi mở tab: `SessionStore` đã sync lúc khởi động và sau đăng nhập. `.refreshable` và nút Retry gọi `refresh()`.
- `remove`: `try await favourites.remove(pokemonId:)`; lỗi → `error`. Thành công không cần thông báo (item biến mất có animation của `List`).

Layout:
- `.loggedOut` → `ContentUnavailableView` (icon `lock`, title `favourite_login_title`, nút `favourite_login_action` → `login()`, id `favourite_login`).
- `.loading` → `ProgressView`; `.failed` → `ErrorView(retry: refresh)`; `.empty` → `ContentUnavailableView(favourite_empty_title, systemImage: "heart", description: favourite_empty_message)`.
- `.items` → **`List`** (không lưới: để có vuốt xóa chuẩn iOS): mỗi hàng `RemoteImage(thumbnailURL, size: 56)` + `displayName` + `displayId`, bấm → `open`; `.swipeActions { Button(role: .destructive) { remove } label: { Label(favourite_remove, systemImage: "trash") } }`; `.contextMenu` có cùng nút. Hàng id `favourite_row_<id>`.
- `OfflineBanner` trên cùng khi `isOffline`. `.refreshable` cho `.items` và `.empty`. `.errorAlert($viewModel.error)`.
- iPad: `AdaptiveSplit` sẵn có — bấm hàng mở Details ở cột phải.

Test (fake repository + store thật): chưa đăng nhập; đăng nhập + đang sync → loading; sync xong rỗng → empty; có item → items; sync lỗi mạng khi rỗng → failed, retry → items; remove lỗi → error, item quay lại; open → `favouritePath`.

## 7. Tab Me — `FeatureMe` (I11a)

Tab `.me`, `.navigationTitle(me_title)`. ViewModel giữ trong `AppContainer.me`.

```swift
@MainActor @Observable
public final class MeViewModel {
    public var session: Session? { get }               // = sessionStore.session
    public let appVersion: String                      // "0.1.0 (1)"
    public let languageName: String                    // L10n.language == "vi" ? me_language_vi : me_language_en
    public var isConfirmingLogout = false
    public private(set) var isLoggingOut = false
    public init(session: SessionStore, router: Router, appVersion: String, openSettings: @escaping @MainActor () -> Void)
    public func login()                                // router.presentLogin()
    public func openSessions()                         // router.push(.sessions)
    public func openLanguageSettings()                 // openSettings() — AppContainer truyền UIApplication.open(openSettingsURLString)
    public func logout() async                         // isLoggingOut → await session.logout() → router.open(.init(tab: .me))
}
```

`.task` của view: `await session.refreshAccount()` khi đã đăng nhập (làm mới tên / email, lỗi bỏ qua).

Layout — `List` (`.insetGrouped`):
- Section tài khoản: đã đăng nhập → hàng lớn: vòng tròn 56pt nền `PokeColor.primaryContainer` chữ cái đầu `displayName` in hoa, `displayName` (`.headline`), `email` (`.secondary`), `me_logged_in_at`(%@ = ngày giờ theo `L10n.language`). Hàng `NavigationLink`-style `me_sessions_title` icon `lock` → `openSessions` (id `me_sessions`). Chưa đăng nhập → hàng `me_login_title` + nút `me_login_action` (id `me_login`).
- Section ngôn ngữ: hàng `me_language` (icon `globe`) giá trị `languageName` (id `me_language`), bấm → `openLanguageSettings()`; footer `me_language_footer`.
- Công tắc `me_share_usage` (icon `chart.bar`, id `me_share_usage`, mặc định bật, hiện cả khi chưa đăng nhập và khi cờ tắt), footer `me_share_usage_footer` (I24, contracts.md §15).
- Section thông tin: `me_version` = `appVersion`.
- Đã đăng nhập: section cuối nút `me_logout` `role: .destructive` (id `me_logout`) → `isConfirmingLogout = true` → `.confirmationDialog(me_logout_confirm_title, message: me_logout_confirm_message)` nút `me_logout` (destructive) + `designsystem_cancel`.

Test: tên ngôn ngữ theo `L10n.language`; logout gọi store + về tab Me; openSessions push (chưa đăng nhập → sheet Login); openLanguageSettings gọi closure. UI test: chưa đăng nhập thấy `me_login`.

### 7a. Sessions (`FeatureMe`, I11a)

`Route.sessions` (push trên tab Me, cần đăng nhập). ViewModel mới mỗi lần (`AppContainer.makeSessionsViewModel()`).

```swift
@MainActor @Observable
public final class SessionsViewModel {
    public enum Phase: Equatable { case loading, loaded([DeviceSession]), failed(AppError) }
    public private(set) var phase: Phase = .loading
    public private(set) var revokingId: String?
    public var confirming: DeviceSession?              // alert xác nhận
    public var error: AppError?
    public init(session: SessionStore)
    public func load() async                           // .task + Retry + .refreshable
    public func revoke(_ device: DeviceSession) async  // gọi sau khi xác nhận
}
```

- `load`: `try await session.sessions()` → sắp `isCurrent` trước rồi `lastUsedAt` giảm dần → `.loaded`; lỗi → `.failed` (đã có dữ liệu thì giữ, đặt `error`).
- `revoke` (bỏ qua `isCurrent`): `revokingId = id` → `session.revokeSession(id:)` → thành công bỏ khỏi list ngay; `.notFound` coi như thành công; lỗi khác → `error`. Cuối `revokingId = nil`.
- Đăng xuất trong lúc đang ở màn này (401) → `RootView` tự đưa về Me vì route cần đăng nhập: `AppShell` `.onChange(of: session.isLoggedIn)` → false → `router.open(.init(tab: router.selectedTab))` (xóa path).

Layout: `List`; mỗi phiên: `deviceName` (rỗng → `me_sessions_unknown_device`), phụ `me_sessions_last_active`(%@ = ngày giờ); phiên hiện tại → nhãn `me_sessions_this_device` màu tint; phiên khác → `.swipeActions` nút destructive `me_logout` và nút `me_logout` dạng `.borderless` ở cuối hàng (hoặc `ProgressView` khi `revokingId == id`) → đặt `confirming` → `.alert(me_sessions_revoke_title(%@ = tên), message: me_sessions_revoke_message(%@))` nút `me_logout` + `designsystem_cancel`. Rỗng → `ContentUnavailableView(me_sessions_empty)`.

Test: tải / lỗi / sắp xếp; revoke phiên hiện tại bị bỏ qua; revoke thành công bỏ khỏi list; 404 coi như thành công; lỗi giữ list + error.

## 8. Tab Explore — `FeatureExplore` (I26a)

Tab `.explore`, `.navigationTitle(explore_title)`, `NavigationStack` (iPhone và iPad). ViewModel giữ trong `AppContainer.explore`. Không gọi API nào; xem được khi chưa đăng nhập.

- **Thẻ** (`ExploreCard.all`, theo thứ tự hiển thị): `id`, `route`, `systemImage`; text `explore_<id>_title` / `_text`. Thẻ ẩn khi cờ `route.feature` tắt. Đang có `quiz` (`questionmark.circle`, §9), `rewards` (`gift`, §12), `collection` (`rectangle.stack`, §15).
- **Layout** (I44: cả thẻ là một nút, không có nút riêng; ba thẻ vừa một màn iPhone 17, không phải cuộn): `ScrollView` (`scrollBounceBehavior(.basedOnSize)`) + lưới `adaptive(minimum: 320)`, rộng tối đa 900 (iPhone một cột, iPad hai cột, thẻ cùng hàng cao bằng nhau), khoảng cách thẻ 12, đệm trong thẻ 20. Ô 64 pt bo góc nền `primaryContainer` với SF Symbol 32 pt (ẩn với VoiceOver), cạnh đó tên (`title3` đậm), giới thiệu (`subheadline`) và chữ nhỏ "Cần đăng nhập" (khi chưa đăng nhập), cuối thẻ mũi tên `chevron.right`. Id `explore_card_<id>`. Chữ cỡ accessibility: ô hình + mũi tên một hàng, chữ xếp dưới, được cuộn.
- **Bấm thẻ**: `router.show(card.route, in: .explore)`. Chưa đăng nhập → sheet Login → đăng nhập xong vào thẳng màn đích; đóng sheet → ở lại Explore.
- **Không còn thẻ**: ẩn tab (navigation.md §1).
- Test: thẻ theo cờ, cổng đăng nhập, bấm hai lần, deeplink, ẩn tab (`ExploreViewModelTests`, `ExploreContainerTests`). Không có UI test.

## 9. Quiz — `FeatureQuiz` (I27)

`Route.quiz` trong tab Explore (ẩn thanh tab), title `quiz_title`. ViewModel tạo mới mỗi lần mở; quay lại từ Details giữ nguyên câu đang xem.

| `Phase` | Hiển thị |
|---|---|
| `loading` | `ProgressView` |
| `playing` | Lượt hôm nay `used/limit`, số dư (chỉ khi cờ `credit_balance` bật), câu hỏi, bóng đen, 4 nút tên (`PokemonFormat.displayName`). Lựa chọn sai bị khóa; sau khi sai hiện "Còn N lượt thử" |
| `submitting(optionId)` | Khóa cả 4 nút, spinner ở nút đã bấm |
| `result` | Ảnh màu mờ dần thay bóng đen, "Chính xác!" / "Chưa đúng", tên, `+N credit` khi được cộng, nút đúng viền xanh ✓, nút sai viền đỏ ✗, "Câu tiếp", "Xem Pokémon" (push Details) |
| `dailyLimit(resetsAt)` | "Mai quay lại nhé", đếm ngược `HH:mm:ss`; về 0 thì tự tải lại **một lần** cho mỗi mốc, còn lại hiện nút "Tải lại" |
| `noQuiz` | "Chưa có quiz mới" |
| `failed` | `ErrorView` + Retry (tải danh sách lỗi) |

- Gửi lỗi (mạng, 5xx...): ở `playing`, khóa 4 nút, giữ lựa chọn, hiện lỗi + "Thử lại" gửi **cùng** `optionId`.
- Quiz không làm được nữa (`.unavailable`) hoặc `result` lạ: bỏ, sang câu sau; hết đợt thì tải đợt mới.
- Số dư và lượt lấy từ response (thay, không cộng), qua `CreditStore.ticket()` + `update`.
- Layout: một cột rộng tối đa 600; 2 cột nút, chữ cỡ accessibility thì 1 cột. Ảnh luôn trên nền sáng (kể cả dark mode). VoiceOver: ảnh là "Bóng đen của một Pokémon" tới khi lộ đáp án; kết quả được đọc lên; trạng thái nút có icon và giá trị đọc, không chỉ màu.
- Test: `QuizViewModelTests`, `QuizRepositoryTests`, `QuizContainerTests`. Không có UI test (cần đăng nhập và API).

## 10. Chatbot — `FeatureChatbot` (I28)

Hợp đồng: api.md §17. `Route.chatbot`, title `chatbot_title`; câu trả lời của bot chỉ có tiếng Việt.

**Nút nổi** (`ChatbotButton`, id `chatbot_button`): góc dưới phải màn gốc của mỗi tab, trên thanh tab. Hiện khi cờ `chatbot` bật, tab đang ở gốc, bàn phím đóng (kể cả chưa đăng nhập: bấm → Login → vào thẳng chatbot). Danh sách chừa chỗ cuối để nút không che.

**Màn chatbot**

| Phần | Nội dung |
|---|---|
| Đầu hội thoại | Số dư (chỉ khi cờ `credit_balance` bật), "Mỗi câu hỏi: N credit" |
| Hội thoại | Câu của user bên phải; bubble của trợ lý bên trái. Đang gửi: "Trợ lý đang trả lời…". Gửi lỗi: "Chưa gửi được" + lỗi + "Thử lại" |
| Đáy | Gợi ý (cuộn ngang), ô nhập nhiều dòng, nút gửi. Bộ đếm `n/200` từ 151 ký tự, đỏ khi quá và khóa nút gửi |

- `phase`: `loading`, `ready`, `failed` (`ErrorView` + Retry, lỗi của `intro`).
- Bubble (`ChatbotBubble`): `text`; `image` (ảnh 220); `pokemon_card`; `pokemon_list` (ngang); `stats` (thanh 0…255 + tổng); `evolution_chain` (cuộn ngang, nhiều nhánh xếp dọc); `compare` (hai cột, không tô bên hơn); lạ / hỏng → chữ `fallbackText`. Bấm Pokémon (ảnh, thẻ, chuỗi, so sánh) → Details, Back về đúng hội thoại.
- Hết credit: nút "Chơi quiz" (khi cờ `quiz` bật) và "Hỏi lại câu này" (cùng `messageId`).
- Một câu đang gửi tại một thời điểm. Đăng xuất / đổi user: bỏ hội thoại, câu trả lời tới muộn bị bỏ.
- Chữ trợ lý hiện dần (tắt khi Reduce Motion). Chữ cỡ accessibility: gợi ý xếp dọc trong phần cuộn, so sánh xếp dọc.
- VoiceOver: mỗi bubble chữ đọc kèm "Bạn:" / "Trợ lý:"; câu trả lời mới và lỗi gửi được thông báo (bubble khác chữ đọc `fallbackText`).
- Test: `ChatbotViewModelTests`, `ChatbotRepositoryTests`, `ChatbotContainerTests`. Không có UI test (cần đăng nhập và API).

## 11. Trang Credit, gói và lịch sử — `FeatureCredit`, `FeaturePayment` (I31, I32, I37, I44)

Hợp đồng: api.md §19.

**Tab Me** (đã đăng nhập), ba hàng riêng:

| Hàng | Hiện khi | Ghi thêm | Mở |
|---|---|---|---|
| Credit | `credit_balance` hoặc `topup` | số dư (chỉ khi `credit_balance`) | `.credit` |
| Gói thành viên | `subscription` | tên gói nếu app đã đọc (không gọi thêm) | `.subscription` |
| Lịch sử thanh toán | `topup` hoặc `subscription` | — | `.transactions` |

**Trang Credit** (`Route.credit`, deeplink `me/credit`, tên màn `credit`; mở khi `credit_balance` hoặc `topup` bật), từ trên xuống:

1. Thẻ số dư (nền theo bộ màu, số lớn) — cờ `credit_balance`.
2. Dòng "Đang xử lý thanh toán…" khi đang xử lý một lần nạp (hiện cả khi `topup` tắt). Trong trang không có gì khác về thanh toán.
3. "Nạp credit": các gói (`credit`, giá VND) — cờ `topup`. Danh sách rỗng: "Hiện chưa bán gói credit nào".
4. Một hàng "Lịch sử credit" có mũi tên, mở trang lịch sử — cờ `credit_balance`. Trang Credit không tải lịch sử.

Kéo xuống tải lại số dư và phần nạp. Nạp xong: số dư tự làm mới. Phần nạp thuộc `FeaturePayment` (`TopUpSections`), `AppShell` ghép vào trang của `FeatureCredit` (`CreditPage`).

**Không nhắc thanh toán bỏ dở** (I49): user có tối đa một thanh toán đang mở (api.md §19.2), đóng trang thì thôi, nó tự hết hạn.

| Sau khi đóng trang / lúc hỏi lại | Hiện (cả trang Credit và màn gói) |
|---|---|
| `pending` (kể cả có `lastFailureCode`), `canceled`, `expired`, hỏi lỗi | không gì cả |
| `processing` | một dòng "Đang xử lý thanh toán…" (vòng xoay + chữ, không nút), chỉ ở màn của thanh toán đó (nạp → Credit, gói → màn gói); nút mua ở cả hai màn bị khóa |
| `succeeded` | alert "Thanh toán thành công" (xem dưới) |

Bấm mua luôn gửi request mới (`requestId` mới) rồi mở `checkoutUrl` nhận được, kể cả khi server trả thanh toán đang xử lý hay của sản phẩm khác. Gửi lại sau lỗi mạng ("Thử lại") giữ `requestId`. App vẫn lưu `userId` + id thanh toán đang mở để nhận ra lần trả xong ngay trước khi app bị tắt (hỏi lặng lẽ lúc mở app / đăng nhập / foreground; kết thúc mà không thành công thì quên).

**Alert thanh toán** (I50; `FeaturePayment/Presentation/Alert`, gắn ở `RootView`, hiện trên mọi màn):

| Alert | Nội dung | Nút |
|---|---|---|
| Nạp credit thành công | "Đã cộng 300 credit. Số dư mới: 420." (không biết số credit → chỉ số dư; không biết số dư → bỏ câu đó) | OK |
| Mua gói thành công | "Bạn đang dùng gói Năm." | OK |
| Không tạo được thanh toán | message của lỗi | "Thử lại" (cùng `requestId`) + "Hủy"; `409 subscription_exists`: chỉ OK |

- Mỗi lần một alert; thành công trước lỗi. Số dư, gói, quyền lợi cập nhật ngay, không chờ bấm OK.
- Chờ tới khi không còn gì che: trang thanh toán và sheet Login đã đóng hẳn, xong onboarding, không ở màn bắt buộc cập nhật, không có tin in-app, alert, dialog hay sheet nào (`PaymentAlertPresenter`, xét lại mỗi 0,3 giây). Bị gỡ mà chưa bấm nút thì hiện lại. Tin in-app không chen vào khi còn alert chờ.
- Mỗi lần thành công báo đúng một lần (tính theo lúc bấm nút). Chưa bấm mà app bị tắt thì lần mở sau hỏi lại và báo; đăng xuất / đổi user thì bỏ.
- Server không trả số credit: app lưu số credit của gói đã bấm cùng thanh toán đang chờ.

**Lịch sử credit** (`Route.creditHistory`, tên màn `credit_history`; cần đăng nhập, cờ `credit_balance`): phân trang cursor, cuộn tới cuối thì tải thêm, kéo tải lại; đang tải / lỗi + "Thử lại" / rỗng chiếm cả màn. Mỗi dòng hai hàng: lý do + số credit (cộng: xanh); ngày giờ + "Số dư: N". Chữ cỡ accessibility: xếp dọc.

**Trang thanh toán**: `CheckoutView` trong sheet của `RootView`. Trang mở: hỏi mỗi 3 giây, có kết quả cuối thì tự đóng. Đóng (Done hoặc vuốt xuống): hỏi ngay; `processing` thì hỏi mỗi 3 giây trong 60 giây, sau đó mỗi 10 giây chừng nào dòng "đang xử lý" còn hiện. Mở lại app / vào foreground: hỏi nếu còn chờ.

**Màn gói** (`Route.subscription`, cờ `subscription`, deeplink `me/subscription`): phần thanh toán (dùng chung với trang Credit); gói hiện tại; bảng gói. Không có phần quyền lợi riêng, không có hàng lịch sử thanh toán (mở từ Me). Tải lại khi: mở màn, kéo, app quay lại từ nền, thanh toán mua gói có kết quả cuối, qua mốc hết kỳ (cộng 2 giây, cách nhau ít nhất 10 giây).

**Gói hiện tại** (gọn): hàng 1 "Gói tháng · •••• 0103" + nút chữ nhỏ ở cuối (vùng chạm 44 pt); hàng 2 theo trạng thái. Không ghi "Đang dùng". Ngày chỉ có ngày; `testMode` thêm giờ đủ giây và một dòng "Chế độ test".

| Trạng thái | Hàng 2 | Nút | Bấm gói kia |
|---|---|---|---|
| chưa có | (một dòng "Chưa có gói") | — | mua cả hai |
| `active` | "Gia hạn <ngày>" | "Hủy" (hỏi lại) | tháng → năm: nâng cấp, đổi ngay; năm → tháng: `plan-change` |
| `canceled` | "Đã hủy · dùng đến <ngày>" | "Nối lại" | như `active` |
| `past_due` | "Gia hạn lỗi · trả trước <ngày>" (đỏ) | "Hủy" (hết ngay) | gói đang nợ: "Trả tiền"; gói kia như `active` |
| `expired` | "Đã hết hạn <ngày>" | — | mua cả hai |

`nextPlanId` → "Kỳ sau chuyển sang …" + "Giữ gói hiện tại" (`plan-change` gói đang dùng).

**Bảng gói**: hai cột "Tháng" | "Năm" (không có cột Miễn phí): tên, giá, mỗi quyền lợi một hàng (`-1` "Tất cả", `0` "Không"; quyền lợi không có `ios` trong `platforms` và `key` lạ thì không hiện), cuối cột là nút "Đăng ký" / "Nâng cấp" / "Đổi khi hết kỳ" / "Trả tiền", hoặc chữ "Đang dùng" / "Từ kỳ sau". Cột gói đang dùng (chưa hết hạn) tô nhẹ. "Phần còn lại của kỳ hiện tại không được hoàn tiền" nằm dưới bảng (compact) hoặc dưới nút nâng cấp (regular). VoiceOver đọc mỗi ô "quyền lợi, gói, giá trị". Chữ cỡ accessibility: xếp chồng từng gói. `409 subscription_exists` → thông báo riêng, nút OK, không có "Thử lại".

**Lịch sử thanh toán** (`Route.transactions`): mọi lần trả bằng tiền thật, hai phần chọn bằng segmented control ghim trên đầu: "Nạp credit" (`type=topup`) | "Gói" (`type=subscription`); hoàn tiền nằm ở phần của thứ được hoàn. Mỗi phần có danh sách, cursor, đang tải, lỗi, rỗng, kéo tải lại riêng và chỉ tải khi được xem lần đầu; đổi phần không tải lại. Mỗi dòng hai hàng: sản phẩm ("Gói 300 credit", "Gói tháng · gia hạn", "… · hoàn tiền"; sản phẩm lạ → tên loại, loại lạ → "Khác") + số tiền (âm khi hoàn); ngày giờ · •••• 4 số + "+300 credit" khi có đổi (chỉ `succeeded`). `failed`: số tiền làm mờ, hàng thứ ba là lý do màu đỏ. Không hiện kỳ gói.

Test: `PaymentStoreTests`, `TopUpViewModelTests`, `CreditViewModelTests`, `CreditHistoryViewModelTests`, `TransactionsViewModelTests`, `PaymentRepositoryTests`, `PaymentContainerTests`, `SubscriptionViewModelTests`, `SubscriptionRepositoryTests`, `PlanOfferTests`. Không có UI test (cần đăng nhập và API).

## 12. Kho quà — trang CMP (I29)

Trang của `pokepoke-crossplatform` (`cmp/`, hợp đồng `docs/host-api.md`); app chỉ dựng khung và cầu nối. `Route.rewards` (kho) và `.rewardsCart` (giỏ) trong tab Explore. Từ thư viện 0.6.0 (I51) giao diện theo [`pokepoke-crossplatform/docs/design.md`](https://github.com/KhangTranMinh/pokepoke-crossplatform/blob/main/docs/design.md).

- **Khung**: push trong stack của tab (không `fullScreenCover`), ẩn thanh điều hướng và thanh tab, trang phủ cả safe area và tự chừa. Trang tự vẽ thanh trên (chevron ở mọi màn, vì app đẩy trang vào stack; không có ✕) và thanh dưới; app không thêm thanh hay nút đóng nào. Vuốt để quay lại bị tắt (sẽ gỡ cả trang từ màn trong, kể cả khi đơn đang gửi).
- **Nhãn công nghệ** (I48): trang tự vẽ nhãn "CMP <version>" / "Flutter <version>" cho người test; app không vẽ gì. `showBadge` bật ở Dev / QA, tắt ở Prod (`App/CrossPlatform/PageBadge.swift`, `#if DEBUGTOOL`), áp dụng cho cả §15.
- **Cầu nối** (`RewardsBridge`): chỉ đúng cặp method + đường dẫn của api.md §18, `GET v1/me/credit`, `GET v1/features`; gọi qua `HTTPClient` (Bearer, refresh, header); trang nhận nguyên mã và body. Trang bị gỡ khỏi stack → hủy request.
- **Callback**: `onClose` → gỡ route; `onOpenTopup` → push `.store` đè lên trang (Back về trang, trang tự tải lại), cờ `topup` tắt → ở lại và báo "tạm dừng"; `onCreditChanged` → `CreditStore`; `onScreenViewed` (`rewards`, `cart`) → `screen_viewed` (route không tự ghi).
- **Đóng trang** → tải lại số dư (cờ `credit_balance` bật): đơn có thể đã gửi mà trang chưa kịp báo.
- **App chặn**: `403 feature_disabled` / cờ tắt → Home + alert; mất phiên khi trang đang hiện → gỡ trang, mở sheet Login; bắt buộc cập nhật → cả cây view bị thay.
- **Giao diện**: ngôn ngữ lấy lúc mở trang; màu do app đưa vào (mục 'Màu của hai trang cross'). Trang CMP nhận màu đúng một lần, nên đổi giao diện hệ hoặc sáng / tối khi đang mở là dựng lại trang ở màn vừa báo (`rewards` / `rewards/cart`), không ghi thêm `screen_viewed`. Đã gửi đơn đổi quà thì không dựng lại cho tới khi trang báo sang màn khác (đơn đang gửi, chưa rõ kết quả hay màn nhận thẻ không bị mất).
- Test: `RewardsBridgeTests`, `RewardsPageTests` (`RewardsHostTests`), `RewardsContainerTests` (`AppShellTests`), `EmbeddedPageControllerTests` (`EmbeddedSharedTests`). Không có UI test (cần đăng nhập và API).

## 13. Avatar, khung, giao diện theo hệ — `FeatureAppearance` (I33)

Hợp đồng: api.md §20. Cờ `appearance`; tắt thì app như trước (không gọi API, giao diện mặc định).

- **`AppearanceStore`** (`AppearanceDomain`): vẽ theo `effective`, không theo `selected`; lưu bản gần nhất kèm userId (mở app mất mạng vẫn vẽ đúng); đăng xuất / đổi user → mặc định ngay, câu trả lời tới muộn bị bỏ. Đọc lại khi: mở app, vào foreground, đổi user, cờ đổi, mở tab Me / màn này, màn gói tải lại hoặc đổi gói, thanh toán mua gói có kết quả.
- **Tab Me** (đã đăng nhập): hàng tài khoản hiện avatar + khung (chưa chọn: chữ cái đầu); hàng "Avatar & giao diện" → `Route.appearance` (cần đăng nhập, cờ `appearance`; không có deeplink).
- **Màn chọn**: avatar + tên; "Chọn avatar" (sheet: lưới Pokémon phân trang, tìm, "Dùng chữ cái đầu"); khung; giao diện; icon app (I34). Bấm là lưu ngay (`PUT` đủ bốn field, chỉ đổi một). Mục khóa ghi "Cần gói tháng / năm", bấm → màn gói (cờ `subscription` tắt thì không bấm được). Đã lưu mà hết gói: "Dùng lại khi có gói". `403 plan_required` → hộp thoại "Cần gói …" + "Xem gói". Id app không có: không liệt kê, vẽ mặc định, giữ nguyên khi lưu.
- **Màu của hai trang cross** (I51, `pokepoke-crossplatform/docs/host-api.md` mục "Màu"): app đưa 12 vai `0xRRGGBB` (`EmbeddedPalette`, một mapping cho cả hai trang), đổi ngay khi giao diện hệ hoặc sáng / tối đổi. `accent`, `onAccent`, `container` = bảng dưới; `gold` = `PokeColor.gold`; màu trung tính là của app iOS: `background` `systemGroupedBackground`, `surface` / `inset` = secondary / tertiary grouped, `text` = `onContainer` = `label`, `outline` = `opaqueSeparator`, `muted` `#636366` / `#AEAEB2` (`secondaryLabel` không đủ 4,5:1), `error` `#D70015` / `#FF6961`.

### Bảng màu (Android chép nguyên)

`PokeTheme` (DesignSystem), đưa xuống qua `\.pokeTheme`. `primary` trùng màu nhấn của pokepoke-crossplatform. Chữ thường trên `primaryContainer` là đen (light) / trắng (dark). Các vai trò khác (nền, `secondary`...) không đổi theo hệ.

| `themeId` | primary light / dark | onPrimary light / dark | primaryContainer light / dark |
|---|---|---|---|
| mặc định | `#BE1E37` / `#FF8A80` | `#FFFFFF` / `#4A0808` | `#FFDADC` / `#7F1420` |
| `fire` | `#B24700` / `#FFA552` | `#FFFFFF` / `#101216` | `#FFE4C7` / `#5A2C00` |
| `water` | `#0B6B9E` / `#6CC7F5` | `#FFFFFF` / `#101216` | `#D3ECFA` / `#003A59` |
| `grass` | `#2E7031` / `#86D489` | `#FFFFFF` / `#101216` | `#D6F0D6` / `#17421A` |
| `electric` | `#7A5900` / `#F6C945` | `#FFFFFF` / `#101216` | `#FFEDB3` / `#473500` |
| `psychic` | `#A8326E` / `#F590C1` | `#FFFFFF` / `#101216` | `#FFE0ED` / `#5E1A3D` |
| `dragon` | `#4B46A8` / `#B0ABFF` | `#FFFFFF` / `#101216` | `#E6E4FF` / `#2C2870` |

| `frameId` | Vòng khung (gradient từ trên trái, light = dark) | Thêm |
|---|---|---|
| `basic` | `#7C93B8` → `#3D5A80` | — |
| `gold` | `#F7D36A` → `#B8860B` → `#F7D36A` | ngôi sao góc dưới phải, nền `#8A6508` |

Test: `AppearanceStoreTests`, `AppearanceViewModelTests`, `AvatarPickerViewModelTests`, `AppearanceRepositoryTests`, `AppearanceRefreshTests`, tương phản ở `DesignSystemTests`. Không có UI test (cần đăng nhập và API).

### Icon app (I34)

- Section "Icon app" dùng cùng hàng chọn / khóa như khung; ẩn khi máy không đổi được icon (`supportsAlternateIcons`). Bấm mục đang hưởng = thử đổi lại (khi lần trước lỗi).
- **`AppIconStore`** (`AppearanceDomain`) giữ icon theo `effective.iconId` qua khe `AppIconSwitcher` (bản thật `AppShell/System/LiveAppIconSwitcher`). Chỉ gọi hệ thống khi: icon cần khác icon đang đặt, scene `.active`, và quyền lợi đã được server trả trong lần chạy này (bản lưu thôi thì không). null / id lạ → mặc định. Đăng xuất / mất phiên → mặc định. Cờ `appearance` tắt (đang đăng nhập) → không đụng. Lỗi: ghi log, không lặp; thử lại sau khi app xuống nền rồi mở lại.
- **File icon**: `xcrun swift scripts/make-icons.swift` sinh 15 `.icon` (3 cấu hình × mặc định + 4). Hình học, Pokéball và dải DEV / QA như I19; chỉ đổi màu nửa trên và nền:

| Icon | nửa trên | nền light | nền dark |
|---|---|---|---|
| mặc định | `#7A1020` | `#BE1E37` | `#4A0808` |
| `fire` | `#B24700` | `#FFA552` | `#5A2C00` |
| `water` | `#0B6B9E` | `#6CC7F5` | `#003A59` |
| `electric` | `#7A5900` | `#F6C945` | `#473500` |
| `dragon` | `#4B46A8` | `#B0ABFF` | `#2C2870` |

- Tên icon phụ: `<icon chính>-<Id>` (`AppIcon-Dev-Fire`), khai ở `ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES` trong `configs/*.xcconfig`. `make lint` kiểm mọi case của `AppIcon` có file và được khai ở cả ba.
- Test: `AppIconStoreTests`, `AppIconLifecycleTests`, `AppearanceViewModelTests`. Kiểm tay: đổi icon trên máy / simulator ở Dev, QA, Prod.

## 14. Tin in-app + tin khuyến khích — `FeatureInAppMessage` (I35)

Hợp đồng: api.md §21.1–§21.3 (§21.4 push theo user chỉ Android). Cờ `inapp_message`.

- **`InAppMessageStore`**: tải khi vào foreground, sau đăng nhập, khi cờ đổi, và khi response bất kỳ có `X-InApp-Pending: 1` (tối đa 1 lần / 10 giây; đã hiện tin trong lần mở này thì bỏ qua header). Header đọc ở `ServerRules` (`HTTPErrorRules.onResponse`) → `HTTPClientHandlers.inAppMessagePending`.
- **Một tin mỗi lần mở app** (lần mở = từ lúc app vào foreground tới lúc xuống nền). Không hiện khi: cập nhật bắt buộc, onboarding, Login, quiz, kho quà, trang Credit / gói, trang thanh toán hoặc đang tạo giao dịch, hay có bất kỳ sheet / cover / alert / dialog nào (`PresentationProbe`). Chưa được thì giữ tin, thử lại mỗi giây. Đang hiện mà sang màn cấm (deeplink) thì gỡ, không báo thêm.
- **Trạng thái tin**: `shown` / `clicked` / `dismissed` ghi vào hàng chờ theo user (UserDefaults) rồi gửi; không phụ thuộc công tắc chia sẻ dữ liệu. Lỗi tạm thời → gửi bù lần sau; `404` / `400` → bỏ. Id đã hiện không hiện lại.
- **Màn**: `popup` = thẻ giữa trên nền mờ; `banner` = thẻ trên cùng, không chặn màn dưới. Tiêu đề, nút đóng (`inappmessage_close`), ảnh (tải xong mới hiện, tối đa 5 giây, lỗi thì không ảnh), nội dung, nút (`inappmessage_button`). Chữ lớn thì cuộn.
- **Nút**: gửi `clicked`, đóng, mở link như deeplink (cùng luật đăng nhập, cờ). Chỉ các đường dẫn api.md §22 (`InAppMessageLink`); ngoài danh sách hoặc null → chỉ đóng.
- **Tab Me**: công tắc "Tin khuyến khích" (đã đăng nhập và cờ `inapp_message` bật); đổi ngay, lỗi thì trả về và hiện alert. Công tắc này áp dụng cho cả tin in-app lẫn push khuyến khích.
- Test: `InAppMessageStoreTests`, `MessagePreferenceStoreTests`, `InAppMessageRepositoryTests`, `InAppMessageWiringTests`.


## 15. Bộ sưu tập — trang Flutter (I30)

Trang của `pokepoke-crossplatform` (`flutter/collection`, hợp đồng `docs/host-api.md` mục "Trang Flutter"; API api.md §18.4); app chỉ dựng khung và cầu nối. `Route.collection` trong tab Explore. Từ package 0.4.0 (I51) giao diện theo [`pokepoke-crossplatform/docs/design.md`](https://github.com/KhangTranMinh/pokepoke-crossplatform/blob/main/docs/design.md). Vào từ thẻ Explore (sau thẻ kho quà) hoặc deeplink `collection`; cờ `collection`, cần đăng nhập.

- **Khung**: như §12 (push, ẩn thanh điều hướng và thanh tab, tắt vuốt để quay lại; nút đóng / quay lại là của trang).
- **Cầu nối** (`CollectionBridge`): đúng một lời gọi `GET v1/me/rewards` qua `HTTPClient`, không query, không body; lời gọi khác → lỗi, không gửi gì. Trang không nhận token.
- **Engine** (`CollectionPageViewController`): tạo khi màn hiện, hủy khi trang bị gỡ khỏi stack; không tạo lúc mở app. Trang không báo màn trong 10 giây → hủy engine, hiện màn lỗi (Thử lại / Đóng).
- **Cấu hình**: ngôn ngữ lấy lúc mở; màu (mục 'Màu của hai trang cross') và `darkTheme` đổi cả khi đang mở (`update(config:)`, không mở lại trang).
- **Callback**: `onClose` → gỡ route; `onScreenViewed("collection")` → `screen_viewed` (route không tự ghi).
- **App chặn**: `403 feature_disabled` / cờ tắt → Home + alert; mất phiên khi trang đang hiện → gỡ trang, mở sheet Login.
- **Tin in-app**: được chen (trang chỉ đọc).
- Test: `CollectionBridgeTests`, `CollectionPageTests` (`CollectionHostTests`, không bật engine), `CollectionContainerTests` (`AppShellTests`). Không có UI test (cần đăng nhập và API).

## 16. Icon và dòng "mô phỏng" (I36)

Mỗi khái niệm một icon, khai ở `DesignSystem` (`PokeIcon`, vẽ bằng `PokeIconView`); màn không tự ghi tên symbol cho các khái niệm này.

| Khái niệm | Icon | Dùng ở |
|---|---|---|
| Credit | ảnh `pokeball` (Poké Ball, cùng path với app Android), luôn màu vàng `#A87200` sáng / `#FFC72C` tối (tương phản ≥ 3:1 trên nền danh sách và nền nhạt của mọi bộ màu); số bên cạnh giữ màu chữ thường | hàng Credit ở Me, thẻ số dư, gói nạp, lịch sử credit trống |
| Chatbot | ảnh `robot` (cùng path với Android; SF Symbols không có robot) | nút nổi và large content viewer của nó |
| Gói subscription | `star` | màn gói, hàng "Gói thành viên" ở Me |
| Lịch sử thanh toán | `receipt`; iOS < 18.2: `scroll` | Me, danh sách trống |
| Tin khuyến khích | `megaphone` | Me |
| Giao diện | `paintpalette` | Me |

Ảnh vector ở `Sources/DesignSystem/Resources/Icons.xcassets` (template), lớn theo Dynamic Type.

Trang Credit (khi có phần nạp), màn gói và lịch sử thanh toán nói "Mô phỏng · đừng nhập thẻ thật" ngay dưới tiêu đề (`SimulatedSubtitle`): iOS 26+ dùng `navigationSubtitle` (một dòng), iOS cũ hơn và chữ cỡ accessibility dùng dòng ghim dưới thanh điều hướng, xuống được nhiều dòng.
