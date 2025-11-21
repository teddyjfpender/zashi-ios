// swift-tools-version: 5.8
import PackageDescription

let package = Package(
  name: "GhostTesting",
  platforms: [.iOS(.v16), .macOS(.v12)],
  products: [.library(name: "GhostTesting", targets: ["GhostTesting"])],
  dependencies: [
    .package(url: "https://github.com/software-mansion/starknet.swift.git", from: "0.14.0"),
    .package(url: "https://github.com/apple/swift-testing.git", from: "0.10.0")
  ],
  targets: [
    .target(
      name: "GhostTesting",
      dependencies: [
        .product(name: "Starknet", package: "starknet.swift")
      ],
      path: "Sources/Testing"
    ),
    .testTarget(
      name: "GhostTestingTests",
      dependencies: [
        "GhostTesting",
        .product(name: "Testing", package: "swift-testing")
      ],
      path: "Tests/TestingTests"
    )
  ]
)
