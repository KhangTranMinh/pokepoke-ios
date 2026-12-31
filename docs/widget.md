# Widget "Pokémon hôm nay" (WidgetKit)

> Trạng thái: **kế hoạch** (2026-12-31), chưa code. Task: I53 ([tasks.md](tasks.md)).
>
> Hai mục "Hành vi" và "Chọn Pokémon theo ngày" phải giống app Android; đổi thì báo để Android đổi theo.

## Hành vi

- Widget ở màn hình chính, hiện một Pokémon mỗi ngày: ảnh, tên, số thứ tự, hệ. Không cần đăng nhập để xem.
- **Android và iOS hiện cùng một Pokémon trong cùng một ngày**, đổi lúc 0 giờ theo giờ của máy.
- Bấm vào mở `<scheme>://pokemon/{id}`, đi đường deeplink đang có: chưa đăng nhập thì Login trước, rồi mới tới Details.
- Hai cỡ: **nhỏ** (ảnh, tên) và **vừa** (thêm số thứ tự, hệ). Sáng / tối theo máy, màu của giao diện mặc định; không theo giao diện theo hệ user chọn trong app.
- **Không cần backend làm gì:** dùng `GET /v1/pokemon/{id}`. Không thêm cờ tính năng.

| Trạng thái | Widget hiện |
|---|---|
| Đang tải lần đầu | Khung chờ |
| Có dữ liệu hôm nay | Pokémon hôm nay |
| Lỗi mạng, có dữ liệu cũ | Giữ Pokémon cũ, thử lại sau |
| Lỗi mạng, chưa có gì | "Chưa tải được", bấm để mở app |

## Chọn Pokémon theo ngày

```
n  = số ngày từ 1970-01-01 tới ngày hôm nay (lịch Gregory, múi giờ của máy)
id = (n × 613) mod 1025 + 1
```

613 và 1025 không có ước chung nên 1025 ngày liền không lặp lại, và hai ngày cạnh nhau cách xa nhau trong danh sách. 1025 là hằng số (National Dex), không lấy theo `total` của API vì `total` gồm cả các dạng đặc biệt có id từ 10001.

Cả hai app phải có test với đúng bảng này:

| Ngày | n | id |
|---|---|---|
| 2026-12-31 | 20818 | 185 |
| 2027-01-01 | 20819 | 798 |
| 2027-01-02 | 20820 | 386 |
| 2028-02-29 | 21243 | 360 |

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
