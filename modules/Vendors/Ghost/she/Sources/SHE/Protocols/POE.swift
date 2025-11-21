import Foundation
import BigInt

// MARK: - Types

public struct PoeInputs {
  public let y: ProjectivePoint
  public let g: ProjectivePoint

  public init(y: ProjectivePoint, g: ProjectivePoint) {
    self.y = y
    self.g = g
  }
}

public struct PoeProof {
  public let A: ProjectivePoint
  public let c: BigInt
  public let s: BigInt

  public init(A: ProjectivePoint, c: BigInt, s: BigInt) {
    self.A = A
    self.c = c
    self.s = s
  }
}

public struct PoeProofWithPrefix {
  public let A: ProjectivePoint
  public let prefix: BigInt
  public let s: BigInt

  public init(A: ProjectivePoint, prefix: BigInt, s: BigInt) {
    self.A = A
    self.prefix = prefix
    self.s = s
  }
}

// MARK: - Verification

/// Verifies a Proof of Exponent (POE) with explicit challenge.
/// - Parameters:
///   - inputs: The public inputs containing y and g
///   - proof: The proof containing A, c, and s
/// - Returns: True if the proof is valid, false otherwise
public func poeVerify(inputs: PoeInputs, proof: PoeProof) -> Bool {
  return poeVerifyInternal(
    y: inputs.y,
    g: inputs.g,
    A: proof.A,
    c: proof.c,
    s: proof.s
  )
}

/// Verifies a Proof of Exponent (POE) with challenge computed from prefix.
/// - Parameters:
///   - inputs: The public inputs containing y and g
///   - proof: The proof containing A, prefix, and s
/// - Returns: True if the proof is valid, false otherwise
public func poeVerifyWithPrefix(inputs: PoeInputs, proof: PoeProofWithPrefix) -> Bool {
  let c = computeChallenge(prefix: proof.prefix, commitments: [proof.A])
  return poeVerifyInternal(
    y: inputs.y,
    g: inputs.g,
    A: proof.A,
    c: c,
    s: proof.s
  )
}

/// Proof of Exponent: validate a proof of knowledge of the exponent `x` such that `y = g ^ x`.
///
/// The sigma protocol runs as follow:
/// ```
///     P:  k <-- R        sends    A = g ^ k
///     V:  c <-- R        sends    c
///     P:  s = k + c*x    sends    s
/// ```
///
/// The verifier asserts: `g^s == A * (y^c)`
///
/// notation: (P)rover (V)erifier (R)andom
///
/// - Parameters:
///   - y: The public key (g^x)
///   - g: The generator point
///   - A: The commitment (g^k)
///   - c: The challenge value
///   - s: The response value (k + c*x)
/// - Returns: True if the proof verification succeeds
public func poeVerifyInternal(
  y: ProjectivePoint,
  g: ProjectivePoint,
  A: ProjectivePoint,
  c: BigInt,
  s: BigInt
) -> Bool {
  let lhs = g.multiplyUnsafe(s)
  let rhs = A.add(y.multiplyUnsafe(c))
  return lhs.equals(rhs)
}

// MARK: - Proving

/// Generates a Proof of Exponent (POE) for knowledge of discrete logarithm x where y = g^x.
///
/// - Parameters:
///   - x: The secret exponent/private key
///   - g: The generator point
///   - prefix: The prefix for challenge computation
/// - Returns: The public inputs and generated proof
public func poeProve(x: BigInt, g: ProjectivePoint, prefix: BigInt) -> (inputs: PoeInputs, proof: PoeProofWithPrefix) {
  let y = g.multiply(x)
  let inputs = PoeInputs(y: y, g: g)

  let k = generateRandom()
  let A = g.multiplyUnsafe(k)
  let c = computeChallenge(prefix: prefix, commitments: [A])
  let s = computeS(k: k, x: x, c: c)

  let proof = PoeProofWithPrefix(A: A, prefix: prefix, s: s)

  return (inputs, proof)
}
