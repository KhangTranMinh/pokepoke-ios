# PokePokeRewards.xcframework

Trang kho quà Compose Multiplatform, build từ repo [`pokepoke-crossplatform`](https://github.com/KhangTranMinh/pokepoke-crossplatform). Chỉ target `RewardsHost` dùng.

- Commit nguồn: `ff4a0752c5f2c9f80a51f61e7906f0ff01a6bc96` (C01).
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
