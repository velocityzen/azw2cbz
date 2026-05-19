// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "azw2cbz",
    platforms: [.macOS(.v15)],
    dependencies: [
        .package(url: "https://github.com/apple/swift-argument-parser", from: "1.3.0"),
        .package(url: "https://github.com/velocityzen/fp-swift", branch: "main"),
        .package(url: "https://github.com/velocityzen/fp-swift-pipe", branch: "main"),
        .package(url: "https://github.com/velocityzen/fp-swift-bracket", branch: "main"),
        .package(url: "https://github.com/velocityzen/FileType", branch: "master"),
    ],
    targets: [
        .executableTarget(
            name: "azw2cbz",
            dependencies: [
                .product(name: "ArgumentParser", package: "swift-argument-parser"),
                .product(name: "FP", package: "fp-swift"),
                .product(name: "FPPipe", package: "fp-swift-pipe"),
                .product(name: "FPBracket", package: "fp-swift-bracket"),
                .product(name: "FileType", package: "FileType"),
            ]
        ),
        .testTarget(
            name: "azw2cbzTests",
            dependencies: [
                "azw2cbz",
                .product(name: "FP", package: "fp-swift"),
                .product(name: "FileType", package: "FileType"),
            ]
        ),
    ]
)
