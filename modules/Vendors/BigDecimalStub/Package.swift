// swift-tools-version: 5.9
import PackageDescription

let package = Package(
  name: "BigDecimal",
  platforms: [
    .iOS(.v15),
    .macOS(.v14)
  ],
  products: [
    .library(
      name: "BigDecimal",
      targets: ["BigDecimal"]
    )
  ],
  targets: [
    .target(
      name: "BigDecimal",
      path: "Sources"
    )
  ]
)
