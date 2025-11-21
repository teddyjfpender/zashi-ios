// swift-tools-version: 5.9
import PackageDescription

let package = Package(
  name: "SHE",
  platforms: [
    .iOS(.v16),
    .macOS(.v13)
  ],
  products: [
    .library(
      name: "SHE",
      targets: ["SHE"]
    )
  ],
  dependencies: [
    .package(url: "https://github.com/attaswift/BigInt.git", from: "5.3.0"),
    .package(url: "https://github.com/apple/swift-crypto.git", from: "3.0.0"),
    .package(url: "https://github.com/software-mansion/starknet.swift.git", from: "0.14.0")
  ],
  targets: [
    .target(
      name: "SHE",
      dependencies: [
        .product(name: "BigInt", package: "BigInt"),
        .product(name: "Crypto", package: "swift-crypto"),
        .product(name: "Starknet", package: "starknet.swift")
      ],
      swiftSettings: [
        // Enable high optimization for Debug to speed up ZK proving in app builds
        .unsafeFlags(["-O", "-cross-module-optimization"], .when(configuration: .debug))
      ]
    ),
    .testTarget(
      name: "SHETests",
      dependencies: ["SHE"]
    )
  ]
)
