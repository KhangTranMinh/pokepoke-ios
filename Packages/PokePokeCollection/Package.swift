// swift-tools-version: 6.0
// Thứ app iOS nhận: build.sh chép file này, Sources/ và hai XCFramework vào một thư mục.
import PackageDescription

let package = Package(
    name: "PokePokeCollection",
    platforms: [.iOS("15.0")],
    products: [.library(name: "PokePokeCollection", targets: ["PokePokeCollection"])],
    targets: [
        .binaryTarget(name: "App", path: "Frameworks/App.xcframework"),
        .binaryTarget(name: "Flutter", path: "Frameworks/Flutter.xcframework"),
        .target(name: "PokePokeCollection", dependencies: ["App", "Flutter"]),
    ]
)
