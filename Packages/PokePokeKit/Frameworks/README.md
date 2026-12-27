# PokePokeRewards.xcframework

Trang kho quà Compose Multiplatform, build từ repo [`pokepoke-crossplatform`](https://github.com/KhangTranMinh/pokepoke-crossplatform). Chỉ target `RewardsHost` dùng.

- Commit nguồn: `d5ecb69f214686aa36974ba8bb69f1ba988693b2` (C03, thư viện 0.3.0).
- Framework động, bản release, **chỉ slice `arm64` cho simulator** (build phải loại `x86_64`, `project.yml` / `Makefile`).
- Bỏ `dSYMs` (và khóa `DebugSymbolsPath` trong `Info.plist`): không dùng để gỡ lỗi Kotlin.

Cập nhật (repo `pokepoke-crossplatform` nằm cạnh repo này, chạy ở gốc repo này):

```sh
(cd ../pokepoke-crossplatform/cmp && JAVA_HOME=$(/usr/libexec/java_home -v 21) ANDROID_HOME=$HOME/Library/Android/sdk \
  ./gradlew :rewards:assemblePokePokeRewardsReleaseXCFramework)
rm -rf Packages/PokePokeKit/Frameworks/PokePokeRewards.xcframework
rsync -a --exclude dSYMs ../pokepoke-crossplatform/cmp/rewards/build/XCFrameworks/release/PokePokeRewards.xcframework \
  Packages/PokePokeKit/Frameworks/
plutil -remove AvailableLibraries.0.DebugSymbolsPath Packages/PokePokeKit/Frameworks/PokePokeRewards.xcframework/Info.plist
```

Rồi sửa commit nguồn ở trên, chạy `make check`.

# Packages/PokePokeCollection

Trang bộ sưu tập Flutter (I30): package Swift chứa `App.xcframework`, `Flutter.xcframework` và lớp bọc Swift, chép nguyên từ repo `pokepoke-crossplatform` (không sửa tay, không format). Chỉ target `CollectionHost` dùng.

- Commit nguồn: `e0bac5c` (F01), Flutter 3.50.4 stable.
- Máy thật dùng bản release, simulator dùng bản debug (JIT), chỉ slice `arm64`. Không có dSYM.
- Mỗi lần cập nhật repo nặng thêm cỡ cả gói (binary không nén delta tốt): chỉ cập nhật khi cần.

Cập nhật (chạy ở gốc repo này):

```sh
FLUTTER=<đường dẫn flutter> ../pokepoke-crossplatform/flutter/collection/native/ios/build.sh
rm -rf Packages/PokePokeCollection
cp -R ../pokepoke-crossplatform/flutter/collection/build/ios-package/PokePokeCollection Packages/
```

Rồi sửa commit nguồn ở trên, chạy `make check`.
