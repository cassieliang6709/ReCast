// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "CastRemote",
    platforms: [.macOS(.v12)],
    dependencies: [],
    targets: [
        .executableTarget(
            name: "CastRemote",
            dependencies: [],
            path: "Sources/CastRemote",
            swiftSettings: [
                .define("DEBUG", .when(configuration: .debug))
            ]
        )
    ]
)
