// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Quench",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "Quench",
            path: "Sources/Quench",
            exclude: ["Resources"]
        ),
        .testTarget(
            name: "QuenchTests",
            dependencies: ["Quench"],
            path: "Tests/QuenchTests"
        ),
    ],
    swiftLanguageVersions: [.v5]
)
