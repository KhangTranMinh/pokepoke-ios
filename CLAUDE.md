# CLAUDE.md

App iOS (SwiftUI) của Poke Poke. Tài liệu: [`docs/`](docs/). App Android: `../pokepoke-android` (repo `KhangTranMinh/pokepoke-android`), backend: `../pokepoke-backend` (repo `KhangTranMinh/pokepoke-backend`, hợp đồng API nằm trong docs của repo đó, ở đây gọi chung là "docs backend").

## Git / GitHub authentication (BẮT BUỘC)

- Remote: `https://github.com/KhangTranMinh/pokepoke-ios.git` (branch chính: `main`).
- **`main` và `release/**` được bảo vệ (ruleset, không có bypass):** chỉ merge qua PR khi check `build` xanh (không cần cập nhật branch theo `main`), chỉ **Create a merge commit**, cấm force push / xoá. Đủ thông tin ở `docs/scaffold.md` §7, không cần mở GitHub.
- **Chỉ user merge PR** — agent không bao giờ merge, không push thẳng `main` (trừ commit khởi tạo repo), không force push `main`.
- **Không bao giờ xoá branch `release/*`**, ở local lẫn remote, kể cả khi đã merge, đã phát hành, hoặc khi được nhờ dọn branch cũ / branch đã merge (khi dọn thì bỏ qua các branch này).
- **Chỉ được dùng token trong `configs/credentials/.env` (biến `GITHUB_TOKEN`)** cho mọi thao tác với GitHub của project này. KHÔNG dùng token/credential global (osxkeychain, `gh auth`, `GITHUB_TOKEN`/`GH_TOKEN` có sẵn trong shell, ...).
- `git push/pull/fetch`: repo đã cấu hình credential helper local (`git config --local credential.helper`) đọc token từ `configs/credentials/.env` và tắt helper global. Không sửa / không thêm helper khác; không nhúng token vào remote URL.
- `gh` CLI / GitHub API: luôn truyền token từ file, ví dụ:
  ```sh
  GH_TOKEN=$(grep '^GITHUB_TOKEN=' configs/credentials/.env | cut -d= -f2-) gh pr create ...
  ```
- Không bao giờ in token ra output, commit file `.env`, hay ghi token vào file nào khác. `configs/credentials/` đã nằm trong `.gitignore`.

## Implement project (dành cho agent)

### Đọc gì, theo thứ tự

1. `docs/tasks.md` → task đầu tiên chưa tick. **Chỉ làm task đó.**
2. Mục "Đọc" của task (đường dẫn tới `docs/plan.md`, `scaffold.md`, `contracts.md`, `navigation.md`, `screens.md`, `debugtool.md`).
3. `docs/plan.md` §3 (luật layer) và §10 (checklist trước commit) — mọi task.
4. API backend: docs của repo `../pokepoke-backend` (gọi chung là "docs backend"). App Android (`../pokepoke-android`) **không cần đọc**: hành vi đã chép đủ vào `docs/screens.md`; chỉ mở khi docs iOS thật sự thiếu, và ghi phần đã bổ sung vào `decisions.md`.

Code đánh dấu **"(đã chạy thử)"** trong docs đã compile + test xanh trên Xcode 27.3: copy nguyên văn, đừng "cải tiến". Phần đặc tả (bảng) thì viết theo đúng tên / chữ ký.

### Quy trình mỗi task

- Task gắn **(user)** do user làm; agent chỉ kiểm tra kết quả, thiếu thì dừng và báo.
- **Mỗi lần chỉ làm 1 task**, mỗi task một branch + một PR. Task chạy nối tiếp nhau, **không chờ merge**: task sau tách branch từ branch của task trước; Opus review trước khi mở PR; user merge theo đúng thứ tự; lỗi phát hiện sau khi đã merge sửa bằng PR riêng.
  1. Task trước đã merge: `git switch main && git pull --ff-only`. Chưa merge: đứng ở branch của task trước. Rồi `git switch -c task/Ixx-<slug>` (vd. `task/I06-app-shell`). Commit docs-only: branch `docs/<slug>`.
  2. Implement → `make format` (tự định dạng; `make lint` phải sạch) → kiểm (mục dưới) in `OK` → rà checklist `docs/plan.md` §10 → tick `[x]` trong `docs/tasks.md` → commit.
  3. Chờ Opus review xong → `git push -u origin <branch>` → `gh pr create` vào `main` (token theo mục trên). Tiêu đề PR = dòng đầu commit; body: tóm tắt, **output cuối của lệnh kiểm**, kiểm tay đã làm, quyết định đã ghi vào `decisions.md`, cuối body có dòng attribution theo quy định của harness.
  4. ⏸ CI đang **tắt build** (CI_SKIP: job `build` chạy trên `ubuntu-latest` chỉ in một dòng — `ci.yml`, `docs/scaffold.md` §7): check `build` xanh trong vài giây, nên **bắt buộc** kiểm ở máy trước khi push và dán dòng `make check-fast: OK` hoặc `make check: OK` vào body PR. Vẫn chờ `gh pr checks <số PR> --watch` cho tới khi xanh. Muốn build thật trên GitHub: `gh workflow run ci.yml --ref <branch>` (token theo mục trên).
  5. Báo user link PR + tóm tắt + DoD / CI + quyết định, rồi làm tiếp task sau nếu được giao. **Không merge**: chỉ user merge.
- **Kiểm ở máy:**
  - Mặc định mỗi task: `make check-fast` (lint + unit test + UI test, chỉ bản Dev).
  - **`make check` đầy đủ** (thêm build QA, Prod, Prod Release và kiểm Prod không có debug tool) khi: task là task cuối của một đợt trong `docs/tasks.md`; hoặc có sửa `project.yml`, `Makefile`, `scripts/`, `configs/`, `Package.swift`, `Info.plist`, `App/DebugTool/`, icon / asset của app, `#if` theo cấu hình, hay thêm thư viện / framework. Không chắc thì chạy đầy đủ.
  - UI test mới: chờ bằng `appears(timeout:)`, không dùng thẳng `waitForExistence`, không `sleep`. Logic kiểm được bằng unit test thì không viết UI test.
- **Mỗi task = đúng 1 commit**: dòng đầu `Ixx: <tóm tắt>` (2 chữ số); body liệt kê ý chính + quyết định; cuối có `Co-Authored-By` theo harness. Lỗi của task trước phát hiện khi làm task sau: sửa trong commit hiện tại, ghi `Fix Iyy: <mô tả>`. Branch chưa merge cần sửa: `git commit --fixup=<commit>` → `GIT_SEQUENCE_EDITOR=: git rebase -i --autosquash main` → `git push --force-with-lease`.
- Không commit `PokePoke.xcodeproj`, `build/`, `configs/credentials/`.
- Tài liệu (ưu tiên khi mâu thuẫn): docs backend > `docs/contracts.md` > `docs/navigation.md` > `docs/screens.md` > `docs/plan.md` > `docs/requirements.md` > tài liệu Android. Chỗ chưa rõ: chọn phương án đơn giản nhất, nhất quán với docs, ghi `docs/decisions.md`. **Không dừng lại để hỏi.**
- Bị kẹt cùng một lỗi > 3 lần: xem bảng lỗi `docs/scaffold.md` §9 và mục "Bẫy Swift 6" bên dưới; vẫn kẹt thì chọn cách đơn giản hơn, ghi `decisions.md` + body PR. Không tắt test / xóa luật để cho xanh.
- API Apple / GoogleSignIn không chắc: đọc header trong Xcode SDK (`xcrun --show-sdk-path --sdk iphonesimulator`) hoặc source package đã tải trong `build/DerivedData/SourcePackages/checkouts/`, không đoán.

## Quy ước code

> Theo cách làm chuẩn của iOS (Swift 6, SwiftUI, Observation, SwiftData), **không** cố giống bản Android. Chi tiết: `docs/plan.md` §3 (10 luật), §3.1 (vì sao).

- Tầng: View → ViewModel (`@MainActor @Observable`) → store dùng chung (`<X>Domain/State`) / protocol repository (`PokemonDomain` cho Pokémon, `<X>Domain` cho feature) ← cài đặt (`PokemonData`, `<X>Data`). `PokemonDomain` là Swift thuần; `<X>Domain` thuần Swift, riêng store `@MainActor @Observable`. ViewModel nhận protocol / store / `Router` qua `init`; không use case chỉ để chuyển tiếp.
- **Cấu trúc thư mục** (chi tiết `docs/plan.md` §4.1): `Sources/{Core,Business,Features,Embedded,App}/<Target>/`; `DesignSystem`, `Localization`, `Navigation`, `ServerRules`, `TestSupport` đứng thẳng dưới `Sources/`; `Tests/` theo cùng cây. Tên module không phụ thuộc nhóm; hai chỗ thư mục khác tên module: `Business/Data` = module `PokemonData` (tránh trùng `Foundation.Data`), `Embedded/Shared` = module `EmbeddedShared`. **File mới thuộc đâu — hỏi lần lượt, dừng ở câu "có" đầu tiên:**
- `DesignSystem`: `Theme/` (màu, bộ màu, khung avatar), `Icon/`, `Components/{State,Image,Pokemon,Layout}/`; component chỉ một feature dùng thì đặt trong feature đó. Test chia như `Sources/`. `make lint` kiểm.
  1. Của một tính năng (kể cả khi feature khác cần dùng)? → `Features/Feature<X>/`. Model, protocol repository, store → `Domain/{Model,Repository,State}` (`<X>Domain`, thứ **duy nhất** feature khác được import); DTO, cache, cài đặt → `Data/{Remote,Local,Repository}` (`<X>Data`); View, ViewModel → `Presentation/` (`Feature<X>`), **mọi feature có màn đều vậy**. Một màn: file nằm thẳng trong `Presentation/` + `Components/`; từ hai màn: mỗi màn một thư mục `Presentation/<Màn>/<Màn>View.swift` [+ `Components/`], file nhiều màn dùng chung ở `Presentation/` (hoặc `Presentation/Components/`). Chỉ tạo tầng cần: không có màn (Analytics, Flag, AppUpdate, Heartbeat) thì không có `Presentation/`. Thêm feature / tầng: sửa danh sách `features` trong `Package.swift`.
  2. Model / repository Pokémon (nhiều feature dùng)? → `Business/Pokemon/{Domain,Data}` (`PokemonDomain`, `PokemonData`); mảng dùng chung mới là một thư mục `Business/<X>/` cùng hình dạng.
  3. Chép sang một app khác (backend khác) dùng được nguyên văn? → `Core/` (`Types`: `AppError`, `AppVersion`; `Storage`: `KeyValueStore`, `SecureStore`, mở store SwiftData; `Networking`: `HTTPClient`, `JSONCoding`).
  4. Quy định riêng của server mình (header mọi request, nghĩa của mã lỗi) → `ServerRules/` (`ClientHeaders`, `HTTPErrorRules.server`; chỉ `AppShell` và `TestSupport` import, test khác dùng `serverErrorRules()` / `serverHeaders(...)` của `TestSupport`); route → `Navigation`; view chung → `DesignSystem`; chuỗi → `Localization`.
  5. Trang đa nền tảng nhúng vào app → một target cầu nối `Embedded/<X>Host` (chỉ nó link framework của trang); phần chung và hành động trang nhờ app → `Embedded/Shared`. Dựng và ghép object, giá trị Info.plist (`AppConfig`), chỉ App target cần → `AppShell/` (ở gốc chỉ có `RootView.swift`; `Container/` = `AppContainer`, `Repositories`, `HTTPClientHandlers` (việc `HTTPClient` nhờ app làm khi gặp 401 / 403 / 426), `Lifecycle/` = `AppLifecycle`, `LinkOpener`, `CrossPlatform/` = phần nối trang đa nền tảng, mỗi trang một file `AppContainer+<Trang>.swift`, `Config/`, `System/`). Fake cho test → `TestSupport`.
  6. **Màn mới được push** (I31f): View tự giữ ViewModel (`@State private var viewModel`, gán trong `init(viewModel:)`), thêm hàm `make<X>ViewModel()` ở `AppContainer+ViewModels.swift` và một nhánh trong `RootView.destination`. Không viết wrapper trong `AppShell`. `init` của ViewModel không có tác dụng phụ (SwiftUI gọi lại rồi bỏ object mới). Repository mới: thêm vào `Repositories`, `AppContainer+Live` và `makeContainer` của test.
  - Luật phụ thuộc (`make lint`, chốt duy nhất vì Swift không chặn import bắc cầu): nhóm `Core` chỉ import `Core`, không nhắc đường dẫn / header / mã lỗi / tên tính năng của app; `<X>Domain` chỉ Types, Storage, `PokemonDomain`, `<Y>Domain` (được `Observation`, `os`, `Synchronization`); `<X>Data` không import `<Y>Data` hay UI; `Feature<X>` import được mọi `<Y>Domain`, không import `*Data`, `PokemonData`, `Networking`, feature khác; chỉ `AppShell` import `<X>Data` và `Feature<X>`; `Navigation` chỉ import `AnalyticsDomain`, `FlagDomain` trong các feature. Cần `HTTPClient` phản ứng riêng → thêm vào `HTTPErrorRules` / tùy chọn của `HTTPRequest`, không viết đường dẫn vào client.
  - Bảng SwiftData: mỗi feature một `ModelContainer`, một file riêng (`<X>Database`, mở bằng `ModelContainer.recreatingIfUnreadable`). Chỉ tạo thư mục khi có file. View con ở `Components/` (trong `Presentation/` hoặc trong thư mục màn), nhiều view cùng một nhóm thì thêm một thư mục con (`Components/Bubbles/`); test chia thư mục như bên `Sources/`, không quá 10 file nằm phẳng; `TestSupport/Fakes/` một fake một file.
- **App đang trong giai đoạn phát triển, chưa có người dùng: không cần quan tâm migration hay tương thích bản cũ (dữ liệu UserDefaults / SwiftData / Keychain đã lưu, deeplink, key, tên sự kiện). Đổi thẳng, không giữ tên cũ, không viết code chuyển dữ liệu. Bỏ quy tắc này khi phát hành prod lần đầu.** App vẫn không được crash với dữ liệu cũ đã lưu: bỏ qua hoặc xóa là đủ.
- **Store và Payment** (`make lint` kiểm): `…Store` chỉ là object giữ trạng thái hoặc nơi lưu dữ liệu (`CreditStore`, `KeyValueStore`); thứ trả bằng tiền thật (nạp credit, gói, lịch sử) là `Payment` (`PaymentRepository`, `PaymentStore`, chuỗi `payment_*`). Kho quà đổi bằng quà là `Rewards`.
- **Một file một kiểu chính**, file mang tên kiểu; không gộp nhiều model / protocol / DTO vào một file. Ngoại lệ: kiểu nhỏ chỉ tồn tại như một phần của kiểu chính (và protocol cùng cài đặt thật duy nhất bé của nó) được đặt cạnh. `make lint` kiểm `<X>Domain` / `PokemonData` / `<X>Domain` / `<X>Data` và luật nhóm (`scripts/check-structure.sh`).
- Lỗi: hàm có thể lỗi là `async throws(AppError)`. Ở chỗ gọi luôn viết `do throws(AppError) { … } catch .cancelled { } catch { self.error = error }` (Swift 6 **không** tự suy ra kiểu lỗi của `do`). Lỗi hệ thống (URLSession, JSON, SwiftData) đổi sang `AppError` bằng `appErrorOf { }` ở tầng Data. Lỗi một lần trên màn → `public var error: AppError?` + `.errorAlert($viewModel.error)`.
- Không `XxxUiState` / `XxxUiAction`: ViewModel có thuộc tính (`public private(set) var`) + hàm. Trạng thái màn là enum nhỏ (`Phase`). Mỗi màn: `XxxViewModel.swift` + `XxxView.swift` (view con stateless có `#Preview`) — `docs/screens.md` §0.
- Kết quả nghiệp vụ không phải lỗi (search không có) là enum trả về (`SearchOutcome`).
- Swift 6 strict concurrency; không `!` / `try!` / `as!` (trừ test và `TestSupport`); không `DispatchQueue`; không `print` (dùng `Logger`); khóa chỉ dùng `Mutex` (Synchronization) hoặc `actor`. `@Model` của SwiftData chỉ dùng trong `@ModelActor`.
- Không hardcode string: `L10n.string("key", args...)`; **cấm `Text("...")` với chuỗi literal** (dùng `Text(verbatim:)` cho dữ liệu). Ngôn ngữ app = ngôn ngữ iOS chọn cho app (Settings → PokePoke → Language), không đổi trong app. Key mới thêm vào `Localizable.xcstrings` cả en + vi, tiền tố theo màn.
- Giá trị theo môi trường chỉ ở `configs/*.xcconfig` → `Info.plist` → `AppConfig`.
- Test: Swift Testing (`@Test("offline with cache returns cached items")`), fake trong `TestSupport` (`FakePokemonRepository`…), không mock framework, không gọi mạng thật. UI test chỉ luồng không cần mạng.

### Bẫy Swift 6 / SwiftUI đã gặp

| Lỗi | Cách đúng |
|---|---|
| `cannot convert value of type 'any Error' to 'AppError'` trong `catch` | Viết `do throws(AppError) {` thay vì `do {` |
| `main actor-isolated ... cannot be called from outside of the actor` trong closure `@Sendable` của test | Class helper khai báo trong test target có `defaultIsolation(MainActor)` bị cô lập MainActor → đặt helper ở `TestSupport` (`CallCounter`, `CallRecorder`) hoặc dùng `actor` |
| `subscript index of type ... in a key path must be Hashable` khi bind `$router.paths[tab]` | Mỗi tab một thuộc tính path (`homePath`…) |
| `converting function value ... loses global actor 'MainActor'` | Khai báo closure `@MainActor (…) -> …` |
| SwiftData: `insert` model trùng `@Attribute(.unique)` xoá mất field cũ | Upsert: fetch theo id, có thì sửa field, không có mới insert (mẫu `PokemonCache`) |
| Test "huỷ giữa chừng" chập chờn với `async let` | Dùng `Task { }` + chờ trạng thái trung gian rồi mới thao tác (mẫu `FavouritesStoreTests`) |
| `Capture of non-Sendable` khi truyền closure vào actor | Closure phải `@Sendable`; giá trị đi qua phải `Sendable` (struct / enum) |
| Truy cập `userInfo` (không Sendable) trong `nonisolated` delegate | Lọc ra `[String: String]` trước rồi mới `await MainActor.run` (mẫu contracts.md §10.1) |
| Ghi thuộc tính của actor từ test | Viết hàm `set...` trong actor fake, gọi `await fake.set...(...)` |
