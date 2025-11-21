import Foundation
import BigInt
@preconcurrency import Starknet

/// Affine point representation (x, y)
public struct AffinePoint: Equatable, Sendable {
  public let x: BigInt
  public let y: BigInt

  public init(x: BigInt, y: BigInt) {
    self.x = x
    self.y = y
  }

  public init(x: Felt, y: Felt) {
    self.x = BigInt(x.toHex().replacingOccurrences(of: "0x", with: ""), radix: 16)!
    self.y = BigInt(y.toHex().replacingOccurrences(of: "0x", with: ""), radix: 16)!
  }
}

/// Projective point representation (X, Y, Z) where x = X/Z, y = Y/Z
public struct ProjectivePoint: Equatable, Sendable {
  public let x: BigInt
  public let y: BigInt
  public let z: BigInt

  public init(x: BigInt, y: BigInt, z: BigInt) {
    self.x = x
    self.y = y
    self.z = z
  }

  /// Identity/point at infinity
  public static let identity = ProjectivePoint(x: 0, y: 1, z: 0)

  /// ZERO point (alias for identity, matches TypeScript naming)
  public static let ZERO = ProjectivePoint.identity

  /// Check if this is the point at infinity
  public var isIdentity: Bool {
    z == 0
  }
}
