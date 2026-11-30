// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "studiostrauhal",
    platforms: [.macOS(.v13)],
    products: [.executable(name: "studiostrauhal", targets: ["studiostrauhal"])],
    targets: [.executableTarget(name: "studiostrauhal", swiftSettings: [.swiftLanguageMode(.v5)])]
)
