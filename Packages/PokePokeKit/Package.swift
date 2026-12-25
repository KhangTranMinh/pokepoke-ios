// swift-tools-version: 6.2
import PackageDescription

/// Target có UI / ViewModel: mặc định chạy trên MainActor.
let mainActor: [SwiftSetting] = [.defaultIsolation(MainActor.self)]

let featureDeps: [Target.Dependency] = ["Core", "Localization", "DesignSystem", "Domain", "AppState", "Navigation"]
// Domain, Core, Networking, AppData KHÔNG dùng defaultIsolation: model / repository chạy ở mọi luồng.
// AppState cũng không: store (SessionStore, FavouritesStore) tự ghi @MainActor, enum lồng bên trong vẫn nonisolated.

let package = Package(
    name: "PokePokeKit",
    defaultLocalization: "en",
    platforms: [.iOS(.v18)],
    products: [
        // Hai product → Xcode đặt tên scheme của package là "PokePokeKit-Package" (Makefile dùng tên này).
        .library(name: "AppShell", targets: ["AppShell"]),
        // Riêng để chỉ App target (và RewardsHostTests) link framework CMP.
        .library(name: "RewardsHost", targets: ["RewardsHost"]),
    ],
    targets: [
        .target(name: "Core"),
        .target(name: "Localization", dependencies: ["Core"], resources: [.process("Resources")]),
        .target(name: "DesignSystem", dependencies: ["Core", "Localization"], swiftSettings: mainActor),
        .target(name: "Networking", dependencies: ["Core"]),
        .target(name: "Domain", dependencies: ["Core"]),
        .target(name: "AppData", dependencies: ["Core", "Networking", "Domain"]),
        .target(name: "AppState", dependencies: ["Core", "Domain"]),
        .target(name: "Navigation", dependencies: ["Core"], swiftSettings: mainActor),
        .target(name: "FeatureOnboarding", dependencies: featureDeps, swiftSettings: mainActor),
        .target(name: "FeatureAuth", dependencies: featureDeps, swiftSettings: mainActor),
        .target(name: "FeatureHome", dependencies: featureDeps, swiftSettings: mainActor),
        .target(name: "FeatureDetails", dependencies: featureDeps, swiftSettings: mainActor),
        .target(name: "FeatureExplore", dependencies: featureDeps, swiftSettings: mainActor),
        .target(name: "FeatureFavourite", dependencies: featureDeps, swiftSettings: mainActor),
        .target(name: "FeatureProfile", dependencies: featureDeps, swiftSettings: mainActor),
        .target(name: "FeatureCredit", dependencies: featureDeps, swiftSettings: mainActor),
        .target(name: "FeatureQuiz", dependencies: featureDeps, swiftSettings: mainActor),
        .target(name: "FeatureChat", dependencies: featureDeps, swiftSettings: mainActor),
        .target(name: "FeatureStore", dependencies: featureDeps, swiftSettings: mainActor),
        .target(
            name: "AppShell",
            dependencies: featureDeps + [
                "Networking", "AppData", "FeatureOnboarding", "FeatureAuth", "FeatureHome",
                "FeatureDetails", "FeatureExplore", "FeatureFavourite", "FeatureProfile", "FeatureCredit",
                "FeatureQuiz", "FeatureChat", "FeatureStore",
            ],
            swiftSettings: mainActor
        ),
        // Trang CMP (I25): cầu nối IosHostApi qua HTTPClient. Target duy nhất dùng PokePokeRewards (Frameworks/README.md).
        .binaryTarget(name: "PokePokeRewards", path: "Frameworks/PokePokeRewards.xcframework"),
        .target(name: "RewardsHost", dependencies: ["Core", "Networking", "PokePokeRewards"]),
        .target(name: "TestSupport", dependencies: ["Core", "Domain", "Networking", "Navigation"]),

        .testTarget(name: "CoreTests", dependencies: ["Core", "TestSupport"]),
        .testTarget(name: "LocalizationTests", dependencies: ["Localization"]),
        .testTarget(name: "DesignSystemTests", dependencies: ["DesignSystem"], swiftSettings: mainActor),
        .testTarget(name: "NetworkingTests", dependencies: ["Networking", "TestSupport"]),
        .testTarget(name: "AppStateTests", dependencies: ["AppState", "TestSupport"]),
        .testTarget(name: "AppDataTests", dependencies: ["AppData", "TestSupport"], resources: [.copy("Fixtures")]),
        .testTarget(name: "NavigationTests", dependencies: ["Navigation"], swiftSettings: mainActor),
        .testTarget(name: "FeatureOnboardingTests", dependencies: ["FeatureOnboarding", "TestSupport"], swiftSettings: mainActor),
        .testTarget(name: "FeatureAuthTests", dependencies: ["FeatureAuth", "TestSupport"], swiftSettings: mainActor),
        .testTarget(name: "FeatureHomeTests", dependencies: ["FeatureHome", "TestSupport"], swiftSettings: mainActor),
        .testTarget(name: "FeatureDetailsTests", dependencies: ["FeatureDetails", "TestSupport"], swiftSettings: mainActor),
        .testTarget(name: "FeatureExploreTests", dependencies: ["FeatureExplore", "TestSupport"], swiftSettings: mainActor),
        .testTarget(name: "FeatureFavouriteTests", dependencies: ["FeatureFavourite", "TestSupport"], swiftSettings: mainActor),
        .testTarget(name: "FeatureProfileTests", dependencies: ["FeatureProfile", "TestSupport"], swiftSettings: mainActor),
        .testTarget(name: "FeatureCreditTests", dependencies: ["FeatureCredit", "TestSupport"], swiftSettings: mainActor),
        .testTarget(name: "FeatureQuizTests", dependencies: ["FeatureQuiz", "TestSupport"], swiftSettings: mainActor),
        .testTarget(name: "FeatureChatTests", dependencies: ["FeatureChat", "TestSupport"], swiftSettings: mainActor),
        .testTarget(name: "FeatureStoreTests", dependencies: ["FeatureStore", "TestSupport"], swiftSettings: mainActor),
        .testTarget(name: "RewardsHostTests", dependencies: ["RewardsHost", "TestSupport"]),
        .testTarget(name: "AppShellTests", dependencies: ["AppShell", "TestSupport"], swiftSettings: mainActor),
    ]
)
