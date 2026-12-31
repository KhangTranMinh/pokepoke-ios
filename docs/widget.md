# Widget "Pokémon hôm nay" (WidgetKit)

> Trạng thái: **kế hoạch** (2026-12-31), chưa code. Task: I53 ([tasks.md](tasks.md)).
>
> Hành vi, các trạng thái, công thức chọn Pokémon và **bảng ngày → id dùng để test**: `../pokepoke-android/docs/design/widget.md` §1–§2 (dùng chung hai app). File này chỉ ghi phần riêng của iOS.

## Thiết kế

- Target app extension `PokePokeWidget` trong `project.yml`, nằm trong target `PokePoke`; bundle id là id của app + `.widget`; dùng chung ba file xcconfig nên có đủ Dev / QA / Prod. Cỡ `systemSmall` và `systemMedium`.
- **Extension tự gọi API, không dùng App Group.** Widget chỉ cần `GET v1/pokemon/{id}` công khai, không cần phiên đăng nhập hay dữ liệu của app. Bớt được entitlement và việc đồng bộ giữa hai tiến trình.
- Dùng lại `Types`, `Networking`, `ServerRules` (header phiên bản app), `PokemonDomain`, `PokemonData`. **Không** link `AppShell`, `RewardsHost`, `CollectionHost`: hai framework CMP / Flutter quá nặng cho extension. Code widget nằm trong một target của `PokePokeKit` để test được.
- Timeline: một mục cho hiện tại, hết hạn lúc 0 giờ hôm sau (`.after`). Lỗi mạng: giữ kết quả cũ lưu trong thư mục của extension, thử lại sau 30 phút. iOS tự quyết lúc chạy thật nên có thể trễ.
- Ảnh tải sẵn trong timeline provider rồi thu nhỏ; view của widget không tự tải ảnh từ mạng.
- Bấm: `widgetURL` = `<scheme>://pokemon/{id}`, đi qua `LinkOpener` đang có.
- Chuỗi trong `Localization`. Chế độ màu của màn hình chính (tinted) phải đọc được chữ.

## Kiểm khi làm

- Widget có theo ngôn ngữ riêng của app (Cài đặt iOS) hay theo ngôn ngữ máy: thử trên simulator, ghi `decisions.md`.
- Dung lượng extension và app tăng bao nhiêu: ghi `decisions.md`.
