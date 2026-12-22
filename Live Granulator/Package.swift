// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "LiveGranulator",
    platforms: [.macOS(.v13)],
    products: [.executable(name: "LiveGranulator", targets: ["LiveGranulator"])],
    targets: [
        .target(name: "GrainDSP"),
        .executableTarget(name: "LiveGranulator", dependencies: ["GrainDSP"])
    ]
)
