// swift-tools-version: 5.9
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "Tongo",
    platforms: [
        .macOS(.v14),
        .iOS(.v16)
    ],
    products: [
        .library(
            name: "Tongo",
            targets: ["Tongo"]),
        .executable(
            name: "TongoBenchmark",
            targets: ["TongoBenchmark"]),
    ],
    dependencies: [
        // Local SHE dependency
        .package(path: "../she"),
        // Starknet Swift SDK
        .package(url: "https://github.com/software-mansion/starknet.swift", from: "0.10.0"),
        // CryptoSwift for XChaCha20-Poly1305
        .package(url: "https://github.com/krzyzanowskim/CryptoSwift.git", from: "1.8.0"),
        // Base58 encoding
        .package(url: "https://github.com/keefertaylor/Base58Swift.git", from: "2.1.0"),
    ],
    targets: [
        .target(
            name: "Tongo",
            dependencies: [
                .product(name: "SHE", package: "she"),
                .product(name: "Starknet", package: "starknet.swift"),
                "CryptoSwift",
                "Base58Swift",
            ],
            swiftSettings: [
                // Optimize in Debug to reduce ZK proof latency in app
                .unsafeFlags(["-O", "-cross-module-optimization"], .when(configuration: .debug))
            ]
        ),
        .testTarget(
            name: "TongoTests",
            dependencies: ["Tongo"]
        ),
        .executableTarget(
            name: "TongoBenchmark",
            dependencies: [
                "Tongo",
                .product(name: "SHE", package: "she"),
            ],
            path: "Sources/TongoBenchmark"
        ),
    ]
)
