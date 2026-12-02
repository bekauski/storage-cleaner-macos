// swift-tools-version: 6.0
import PackageDescription

let strictSettings: [SwiftSetting] = [
    .enableUpcomingFeature("MemberImportVisibility"),
    .enableUpcomingFeature("ExistentialAny"),
]

let package = Package(
    name: "StorageCleaner",
    platforms: [.macOS(.v15)],
    products: [
        .executable(name: "StorageCleaner", targets: ["StorageCleaner"]),
        .executable(name: "storage-scan", targets: ["StorageScan"]),
        .library(name: "StorageCore", targets: ["StorageCore"]),
    ],
    targets: [
        .target(name: "StorageCore", swiftSettings: strictSettings),
        .executableTarget(
            name: "StorageCleaner",
            dependencies: ["StorageCore"],
            exclude: ["Resources"],
            swiftSettings: strictSettings
        ),
        .executableTarget(name: "StorageScan", dependencies: ["StorageCore"], swiftSettings: strictSettings),
        .testTarget(name: "StorageCoreTests", dependencies: ["StorageCore"], swiftSettings: strictSettings),
    ]
)
