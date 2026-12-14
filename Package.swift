// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MizuProxy",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "MizuProxy", targets: ["MizuProxy"])
    ],
    targets: [
        .executableTarget(
            name: "MizuProxy",
            path: "Sources/MizuProxy"
        )
    ]
)
