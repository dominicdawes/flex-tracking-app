// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FlexCore",
    platforms: [.iOS(.v18), .watchOS(.v11), .macOS(.v15)],
    products: [.library(name: "FlexCore", targets: ["FlexCore"])],
    targets: [
        .target(name: "FlexCore", resources: [.process("Resources")]),
        .testTarget(name: "FlexCoreTests", dependencies: ["FlexCore"]),
    ]
)
