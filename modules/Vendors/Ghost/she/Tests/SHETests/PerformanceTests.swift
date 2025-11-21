import Testing
import Foundation
import BigInt
@testable import SHE

/// Performance diagnostic tests to identify bottlenecks
struct PerformanceTests {
  @Test func fieldInversionSpeed() {
    // Test how long a single field inversion takes
    let a = BigInt(12345678)
    let start = Date()
    let _ = StarkCurve.fieldInv(a)
    let elapsed = Date().timeIntervalSince(start)
    print("⏱️  Field inversion took: \(elapsed)s")
  }

  @Test func pointDoublingSpeed() {
    // Test point doubling without inversion
    let p = ProjectivePoint(x: BigInt(1), y: BigInt(2), z: BigInt(1))
    let start = Date()
    let _ = StarkCurve.double(p)
    let elapsed = Date().timeIntervalSince(start)
    print("⏱️  Point doubling took: \(elapsed)s")
  }

  @Test func smallScalarMultiplication() {
    // Test multiplication by small scalar
    let g = StarkCurve.generator
    let start = Date()
    let _ = g.multiply(BigInt(7))  // Just 7*G
    let elapsed = Date().timeIntervalSince(start)
    print("⏱️  7*G multiplication took: \(elapsed)s")
  }

  @Test func affineConversionSpeed() {
    // Test conversion to affine (requires inversion)
    let p = ProjectivePoint(x: BigInt(1), y: BigInt(2), z: BigInt(3))
    let start = Date()
    let _ = StarkCurve.toAffine(p)
    let elapsed = Date().timeIntervalSince(start)
    print("⏱️  Affine conversion took: \(elapsed)s")
  }
}
