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
        .target(
            name: "libdarwinbox",
            path: "Sources/libdarwinbox",
            publicHeadersPath: "include",
            linkerSettings: [
                .linkedFramework("Security"),
            ]
        ),
        .executableTarget(
            name: "darwinbox",
            dependencies: ["libdarwinbox"],
            path: "Sources/darwinbox"
        ),
    ]
)
