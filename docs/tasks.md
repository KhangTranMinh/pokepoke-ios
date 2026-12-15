# Poke Poke iOS — Danh sách task

> Làm **tuần tự** từ I00. Quy trình (branch, 1 commit, PR, user merge): `CLAUDE.md`. Điểm chưa rõ: chọn phương án đơn giản nhất, nhất quán với app Android, ghi [`decisions.md`](decisions.md).
>
> DoD chung (từ I01): `make check` xanh (build Dev / QA / Prod cho simulator + toàn bộ test); không string hardcode; module mới có test; CI xanh. Hành vi UI đối chiếu app Android (`../pokepoke-android/docs/design/screens.md`) và API (`../pokepoke-backend/docs/api.md`), không đoán.

## Giai đoạn 0 — Chuẩn bị

- [ ] **I00 (user): Cài công cụ + OAuth client.**
  - Cài **Xcode** từ App Store (bản stable mới nhất), mở một lần để cài thêm component và một iOS Simulator runtime; `sudo xcode-select -s /Applications/Xcode.app`. Agent kiểm: `xcodebuild -version`, `xcrun simctl list runtimes` có iOS.
  - `brew install xcodegen`.
  - Google Cloud Console → **Credentials → Create OAuth client ID → iOS**: project `pokepoke2026` cho `com.khangtm.pokepoke.dev` và `com.khangtm.pokepoke.qa`; project `pokepoke2026-prod` cho `com.khangtm.pokepoke`. Không cần App Store ID / Team ID. Gửi agent 3 client ID (không phải bí mật).
  - Đặt token GitHub cho repo này vào `configs/credentials/.env` (`GITHUB_TOKEN=...`).
  DoD: agent kiểm được Xcode + simulator + xcodegen; có 3 iOS client ID.

## Giai đoạn 1 — Khung

- [ ] **I01: Khung project.** `project.yml` (XcodeGen) + app target `PokePoke` + Swift Package `Packages/PokePokeKit` (target rỗng theo plan.md §3, mỗi target một test nhỏ); 3 xcconfig (plan.md §4) + 3 scheme; `Info.plist` đọc giá trị xcconfig → `AppConfig`; String Catalog en / vi; `Makefile` (`generate`, `build`, `test`, `check`); `.github/workflows/ci.yml` chạy `make check` trên macOS; màn hình tạm hiển thị `ENV_NAME` + `BASE_URL`.
  DoD: `make check` xanh; cả 3 app cài song song trên cùng simulator, mỗi app hiện đúng env; CI xanh.
- [ ] **I02: App shell + onboarding + đổi ngôn ngữ.** `DesignSystem` cơ bản; `Router` + 3 tab (Home / Favourite / Me) + interceptor onboarding; Onboarding lần đầu (giống Android); chọn ngôn ngữ en / vi lưu cục bộ, đổi không restart (`.environment(\.locale)` + bundle theo ngôn ngữ); iPad bố cục thích ứng (sidebar / tab).
  DoD: test Router + ViewModel; XCUITest: lần đầu thấy onboarding, lần sau không.
- [ ] **I03: Hạ tầng mạng.** `Network`: `HTTPClient`, header chung (api.md đầu file), đọc body lỗi §7, `DataResult`; `X-Device-Name` = tên model (simulator: `"<model> (Simulator)"`).
  DoD: test với `URLProtocol` giả: header đủ, map lỗi theo `code`, lỗi mạng, JSON hỏng.

## Giai đoạn 2 — Tính năng

- [ ] **I04: Home — danh sách + tìm kiếm.** api.md §3.1, §3.3; phân trang 20, tìm gần đúng, đóng search quay lại danh sách; ảnh `thumbnailUrl`; trạng thái loading / lỗi / thử lại.
- [ ] **I05: Details.** api.md §3.2; thông tin, ảnh, kỹ năng, chỉ số, tiến hóa (bấm mở Pokémon khác); nút favourite (tạm ẩn tới I07).
- [ ] **I06: Đăng nhập Google + session.** GoogleSignIn-iOS (`clientID` = `GOOGLE_IOS_CLIENT_ID`, `serverClientID` = `GOOGLE_SERVER_CLIENT_ID`), `POST /v1/auth/google`, lưu token Keychain; interceptor auth (Details / phiên cần đăng nhập, Favourite / Me hiện nút); 401 → xóa phiên; đăng xuất (`POST /v1/auth/logout`, lỗi bỏ qua). Kiểm Keychain trên simulator không có team (plan.md §4), ghi decisions.
  DoD thêm (user): đăng nhập Google thật trên simulator bản Dev → `authenticated`.
- [ ] **I07: Favourite.** api.md §6; server là nguồn chuẩn, cache SwiftData xem offline, cập nhật lạc quan + hoàn tác khi lỗi; tab Favourite + nút trên Details; tải ngầm sau đăng nhập (như Android T25f).
- [ ] **I08: Tab Me.** api.md §5: tài khoản, danh sách phiên (`current`), đăng xuất phiên khác, phiên bản app, đăng xuất, đổi ngôn ngữ.

## Giai đoạn 3 — Điều hướng ngoài app + giám sát

- [ ] **I09: Deeplink.** plan.md §6; `onOpenURL`; luồng onboarding / login chặn rồi đi tiếp như Android deeplinks.md §3. Ghi lệnh thử `xcrun simctl openurl` vào README.
- [ ] **I10: Notification giả lập.** plan.md §5; xin quyền sau onboarding một lần; `Tools/push/*.apns`; bấm → deeplink. Test parse payload; XCUITest nếu khả thi.
- [ ] **I11: Heartbeat.** api.md §11 (`platform` = `ios`, `flavor` = `ENV_NAME`, `buildNumber` = `CFBundleVersion`); gửi khi vào foreground ≥ 15 phút + ngay khi đăng nhập / đăng xuất / đổi ngôn ngữ / đổi quyền notification; 401 không xóa phiên. Cần backend B14.
  DoD thêm (user): mở app Dev → hiện ở `https://pokepoke-dev.duckdns.org/admin/devices` với nền tảng iOS.
