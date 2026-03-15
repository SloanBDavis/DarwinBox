// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DarwinBox",
    platforms: [
        .macOS(.v14),
    ],
    products: [
        .executable(name: "darwinbox", targets: ["darwinbox"]),
    ],
    targets: [
        .executableTarget(
            name: "darwinbox",
            path: "Sources/darwinbox"
        ),
    ]
)
