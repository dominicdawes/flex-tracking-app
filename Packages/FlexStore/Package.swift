// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FlexStore",
    platforms: [.iOS(.v18), .watchOS(.v11), .macOS(.v15)],
    products: [.library(name: "FlexStore", targets: ["FlexStore"])],
    dependencies: [
        .package(path: "../FlexCore"),
        .package(url: "https://github.com/groue/GRDB.swift.git", from: "7.12.1"),
    ],
    targets: [
        .target(name: "FlexStore", dependencies: [
            "FlexCore",
            .product(name: "GRDB", package: "GRDB.swift"),
        ], resources: [.process("Resources")]),
        .testTarget(name: "FlexStoreTests", dependencies: ["FlexStore", "FlexCore", .product(name: "GRDB", package: "GRDB.swift")], exclude: ["Fixtures"]),
    ]
)
