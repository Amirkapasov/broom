// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Broom",
    platforms: [.macOS("26.0")],
    targets: [
        .executableTarget(
            name: "Broom",
            path: "Sources/Broom",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(
            name: "BroomTests",
            dependencies: ["Broom"],
            path: "Tests/BroomTests",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
    ]
)
