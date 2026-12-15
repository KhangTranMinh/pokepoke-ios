# CLAUDE.md

App iOS (SwiftUI) của Poke Poke. Tài liệu: [`docs/`](docs/). App Android: `../pokepoke-android` (repo `KhangTranMinh/pokepoke-android`), backend: `../pokepoke-backend` (repo `KhangTranMinh/pokepoke-backend`, hợp đồng API ở `docs/api.md`).

## Git / GitHub authentication (BẮT BUỘC)

- Remote: `https://github.com/KhangTranMinh/pokepoke-ios.git` (branch chính: `main`).
- **Chỉ user merge PR** — agent không bao giờ merge, không push thẳng `main` (trừ commit khởi tạo repo), không force push `main`.
- **Chỉ được dùng token trong `configs/credentials/.env` (biến `GITHUB_TOKEN`)** cho mọi thao tác với GitHub của project này. KHÔNG dùng token/credential global (osxkeychain, `gh auth`, `GITHUB_TOKEN`/`GH_TOKEN` có sẵn trong shell, ...).
- `git push/pull/fetch`: repo đã cấu hình credential helper local (`git config --local credential.helper`) đọc token từ `configs/credentials/.env` và tắt helper global. Không sửa / không thêm helper khác; không nhúng token vào remote URL.
- `gh` CLI / GitHub API: luôn truyền token từ file, ví dụ:
  ```sh
  GH_TOKEN=$(grep '^GITHUB_TOKEN=' configs/credentials/.env | cut -d= -f2-) gh pr create ...
  ```
- Không bao giờ in token ra output, commit file `.env`, hay ghi token vào file nào khác. `configs/credentials/` đã nằm trong `.gitignore`.

## Implement project (dành cho agent)

- **Bắt đầu từ [`docs/tasks.md`](docs/tasks.md)**: làm task đầu tiên chưa tick, theo đúng thứ tự, đủ DoD rồi mới sang task sau. Task gắn **(user)** do user làm; agent chỉ kiểm tra kết quả (vd. `xcodebuild -version`), thiếu thì dừng và báo.
- **Mỗi lần chỉ làm 1 task**, mỗi task một branch + một PR:
  1. `git switch main && git pull --ff-only`, rồi `git switch -c task/Ixx-<slug>` (vd. `task/I03-home`). Commit docs-only: branch `docs/<slug>`.
  2. Implement → DoD xanh ở local (`make check`, từ I01) → tick `[x]` trong `docs/tasks.md` → commit.
  3. `git push -u origin <branch>` → `gh pr create` vào `main` (token theo mục trên). Tiêu đề PR = dòng đầu commit; body: tóm tắt, kết quả DoD, quyết định đã ghi vào `decisions.md`, cuối body có dòng attribution theo quy định của harness.
  4. Chờ CI (khi đã có workflow, từ I01): `gh pr checks <số PR> --watch`. Đỏ → sửa trên branch (quy tắc fixup bên dưới).
  5. **Dừng lại**: báo user link PR + tóm tắt + DoD / CI + quyết định. **Không merge.**
- **Mỗi task = đúng 1 commit**: dòng đầu `Ixx: <tóm tắt>` (2 chữ số); body liệt kê ý chính + quyết định; cuối có `Co-Authored-By` theo harness. Lỗi của task trước phát hiện khi làm task sau: sửa trong commit hiện tại, ghi `Fix Iyy: <mô tả>`. Branch chưa merge cần sửa: `git commit --fixup=<commit>` → `GIT_SEQUENCE_EDITOR=: git rebase -i --autosquash main` → `git push --force-with-lease`.
- Tài liệu (ưu tiên khi mâu thuẫn): backend `api.md` > `docs/plan.md` > `docs/requirements.md` > tài liệu Android (chỉ để tham khảo hành vi). Chỗ chưa rõ: chọn phương án đơn giản nhất, nhất quán với app Android, ghi `docs/decisions.md`. **Không dừng lại để hỏi.**
- API Apple / thư viện không chắc (SwiftUI mới, Observation, Swift Testing, GoogleSignIn): đọc header / doc trong Xcode SDK hoặc source của package đã pin, không đoán.

## Quy ước code

- Kiến trúc và module: `docs/plan.md` §2–§3. View → ViewModel (`@Observable @MainActor`) → UseCase → Repository protocol (Domain); cài đặt Repository, DTO, API ở Data (`internal`/`package`). ViewModel chỉ biết UseCase + Router; không `try`/`catch` trong ViewModel / UseCase: Repository là chỗ duy nhất bắt lỗi, trả `DataResult`, UseCase trả `AppResult` (giống Android `layers.md`).
- Swift 6 strict concurrency; không `!` force unwrap / `try!` (trừ test); không `DispatchQueue.main.async` trong code mới (dùng `@MainActor` / `async`).
- Không hardcode string: mọi text nằm trong String Catalog `Localizable.xcstrings` của module `Localization` (en + vi), key có tiền tố màn (`home_`, `details_`...).
- Giá trị theo môi trường (base URL, scheme, client ID) chỉ ở `Configs/*.xcconfig`, đọc qua `Info.plist` → `AppConfig`; không hardcode trong code.
- Test: Swift Testing (`@Test("offline with cache emits content once")`), fake thay cho mock framework; không gọi mạng thật.
