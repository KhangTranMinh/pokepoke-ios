# Quyết định

| Ngày | Task | Quyết định | Lý do / tham chiếu |
|---|---|---|---|
| 2026-12-15 | – | App iOS viết native **SwiftUI** ở repo riêng `pokepoke-ios`, không chuyển app Android sang Kotlin Multiplatform | App Android dùng Hilt / Compose Android / Room, chuyển KMP tốn công hơn nhiều; nghiệp vụ đã nằm ở backend nên app iOS chủ yếu là UI |
| 2026-12-15 | – | Chỉ chạy simulator, không tài khoản Apple Developer: bỏ push thật (thay bằng `simctl push`), bỏ universal link, bỏ phát hành; chỉ 3 cấu hình Dev / QA / Prod (không `stg`) | Theo yêu cầu user |
| 2026-12-15 | – | XcodeGen (`project.yml`) thay cho commit `.xcodeproj`; module bằng một Swift Package local nhiều target; thư viện ngoài duy nhất GoogleSignIn-iOS | Agent sửa được bằng text, tránh conflict pbxproj; giảm phụ thuộc |
