// swift-tools-version: 5.9
import PackageDescription

let package = Package(
  name: "WalletSDK",
  platforms: [.iOS(.v16), .macOS(.v14)],  // Aligned to Zashi toolchain
  products: [.library(name: "WalletSDK", targets: ["WalletSDK"])],
  dependencies: [
    .package(url: "https://github.com/software-mansion/starknet.swift.git", from: "0.14.0"),
    .package(url: "https://github.com/apple/swift-crypto.git", from: "3.0.0"),
    .package(url: "https://github.com/Sajjon/K1.git", from: "0.3.0"),
    .package(url: "https://github.com/attaswift/BigInt.git", from: "5.3.0"),
    // Local dependencies for Tongo integration
    .package(path: "../tongo"),
    .package(path: "../she")
  ],
  targets: [
    .target(
      name: "WalletSDK",
      dependencies: [
        .product(name: "Starknet", package: "starknet.swift"),
        .product(name: "Crypto", package: "swift-crypto"),
        .product(name: "K1", package: "K1"),
        .product(name: "BigInt", package: "BigInt"),
        .product(name: "Tongo", package: "tongo"),
        .product(name: "SHE", package: "she")
      ],
      swiftSettings: [
        // Propagate high optimization for Debug builds used by the app
        .unsafeFlags(["-O", "-cross-module-optimization"], .when(configuration: .debug))
      ]
    ),
    .testTarget(
      name: "WalletSDKTests",
      dependencies: [
        "WalletSDK",
        .product(name: "Tongo", package: "tongo"),
        .product(name: "SHE", package: "she")
      ]
    )
  ]
)
