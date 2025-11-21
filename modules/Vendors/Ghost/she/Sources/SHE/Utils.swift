import Foundation
import BigInt
@preconcurrency import Starknet
import Crypto

/// Generates a cryptographically secure random bigint within the curve order.
/// - Returns: A random scalar value suitable for cryptographic operations
public func generateRandom() -> BigInt {
  // Generate 32 random bytes
  var bytes = [UInt8](repeating: 0, count: 32)
  _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)

  // Convert to BigInt (unsigned interpretation)
  let random = BigInt(sign: .plus, magnitude: BigUInt(Data(bytes)))

  // Reduce modulo curve order and ensure positive result
  var result = random % CURVE_ORDER
  if result < 0 {
    result = result + CURVE_ORDER
  }
  return result
}

/// Checks if a given number is within the valid curve order range.
/// - Parameter number: The number to validate
/// - Returns: True if the number is less than CURVE_ORDER, false otherwise
public func inCurveOrder(_ number: BigInt) -> Bool {
  return number < CURVE_ORDER
}

/// Casts a felt252 into the curve order using modulo operation.
///
/// This is used mainly in challenge computation. The difference between
/// a felt252 and CURVE_ORDER is ~ 2^70, so the chances of hashing
/// anything and not landing inside CURVE_ORDER are ~ 2^70/2^252 (negligible).
///
/// - Parameter number: The felt252 value to cast into curve order
/// - Returns: The number modulo CURVE_ORDER
public func reduceModuloOrder(_ number: BigInt) -> BigInt {
  return number % CURVE_ORDER
}

/// Computes a challenge value using Poseidon hash from a prefix and array of commitments.
///
/// Used in sigma protocols for generating verifier challenges (Fiat-Shamir transform).
///
/// - Parameters:
///   - prefix: The prefix value to include in the hash
///   - commitments: Array of elliptic curve points
/// - Returns: The computed challenge value within curve order
public func computeChallenge(prefix: BigInt, commitments: [ProjectivePoint]) -> BigInt {
  var felts: [Felt] = []

  // Add prefix - convert BigInt to hex string, ensure proper format
  let prefixBytes = prefix.serialize()
  let prefixHex = "0x" + Data(prefixBytes).map { String(format: "%02x", $0) }.joined()
  if let prefixFelt = Felt(fromHex: prefixHex) {
    felts.append(prefixFelt)
  } else {
    felts.append(Felt.zero)
  }

  // Add commitment coordinates
  for commitment in commitments {
    let affine = commitment.toAffine()

    // Convert x coordinate
    let xBytes = affine.x.serialize()
    let xHex = "0x" + Data(xBytes).map { String(format: "%02x", $0) }.joined()
    if let xFelt = Felt(fromHex: xHex) {
      felts.append(xFelt)
    } else {
      felts.append(Felt.zero)
    }

    // Convert y coordinate
    let yBytes = affine.y.serialize()
    let yHex = "0x" + Data(yBytes).map { String(format: "%02x", $0) }.joined()
    if let yFelt = Felt(fromHex: yHex) {
      felts.append(yFelt)
    } else {
      felts.append(Felt.zero)
    }
  }

  // Hash with Poseidon
  let hashResult = StarknetPoseidon.poseidonHash(felts)

  // Convert result to BigInt
  let hashHex = hashResult.toHex().replacingOccurrences(of: "0x", with: "")
  let hashBigInt = BigInt(hashHex, radix: 16) ?? BigInt(0)

  return reduceModuloOrder(hashBigInt)
}

/// Computes the s (response, sometimes called z) value in sigma protocols.
///
/// Formula: s = k + x * c mod CURVE_ORDER
///
/// - Parameters:
///   - k: The random nonce value
///   - x: The secret/witness value
///   - c: The challenge value
/// - Returns: The computed s value for the proof
public func computeS(k: BigInt, x: BigInt, c: BigInt) -> BigInt {
  return (k + x * c) % CURVE_ORDER
}

// MARK: - BigInt XOR Extension

/// Adds XOR operator support for BigInt
/// Used in bit protocols for challenge splitting: c1 = c ^ c0
/// Note: Swift already declares ^ operator, we just provide the BigInt implementation
extension BigInt {
  /// Bitwise XOR operation for BigInt values
  /// - Parameters:
  ///   - lhs: Left-hand side BigInt
  ///   - rhs: Right-hand side BigInt
  /// - Returns: The XOR result as BigInt
  public static func ^ (lhs: BigInt, rhs: BigInt) -> BigInt {
    // XOR is performed on the magnitude (absolute values)
    let result = lhs.magnitude ^ rhs.magnitude
    return BigInt(result)
  }
}
