import Foundation
import BigInt

// MARK: - Types

public struct Poe2Inputs {
  public let y: ProjectivePoint
  public let g1: ProjectivePoint
  public let g2: ProjectivePoint

  public init(y: ProjectivePoint, g1: ProjectivePoint, g2: ProjectivePoint) {
    self.y = y
    self.g1 = g1
    self.g2 = g2
  }
}

public struct Poe2Proof {
  public let A: ProjectivePoint
  public let c: BigInt
  public let s1: BigInt
  public let s2: BigInt

  public init(A: ProjectivePoint, c: BigInt, s1: BigInt, s2: BigInt) {
    self.A = A
    self.c = c
    self.s1 = s1
    self.s2 = s2
  }
}

public struct Poe2ProofWithPrefix {
  public let A: ProjectivePoint
  public let prefix: BigInt
  public let s1: BigInt
  public let s2: BigInt

  public init(A: ProjectivePoint, prefix: BigInt, s1: BigInt, s2: BigInt) {
    self.A = A
    self.prefix = prefix
    self.s1 = s1
    self.s2 = s2
  }
}

// MARK: - Verification

/// Verifies a Proof of Exponent 2 (POE2) with explicit challenge.
/// - Parameters:
///   - inputs: The public inputs containing y, g1, g2
///   - proof: The proof containing A, c, s1, s2
/// - Returns: True if the proof is valid, false otherwise
public func poe2Verify(inputs: Poe2Inputs, proof: Poe2Proof) -> Bool {
  return poe2VerifyInternal(
    y: inputs.y,
    g1: inputs.g1,
    g2: inputs.g2,
    A: proof.A,
    c: proof.c,
    s1: proof.s1,
    s2: proof.s2
  )
}

/// Verifies a Proof of Exponent 2 (POE2) with challenge computed from prefix.
/// - Parameters:
///   - inputs: The public inputs containing y, g1, g2
///   - proof: The proof containing A, prefix, s1, s2
/// - Returns: True if the proof is valid, false otherwise
public func poe2VerifyWithPrefix(inputs: Poe2Inputs, proof: Poe2ProofWithPrefix) -> Bool {
  let c = computeChallenge(prefix: proof.prefix, commitments: [proof.A])
  return poe2VerifyInternal(
    y: inputs.y,
    g1: inputs.g1,
    g2: inputs.g2,
    A: proof.A,
    c: c,
    s1: proof.s1,
    s2: proof.s2
  )
}

/// Proof of Exponent 2: validate a proof of knowledge for the exponents `y = g1^x1 g2^x2`,
/// where `x1` and `x2` are secret and the bases `g1, g2` are public.
///
/// The sigma protocol (formally known as Okamoto's protocol) runs as follows:
/// ```
///     P:  k1,k2 <-- R        sends    A = g1^k1 g2^k2
///     V:  c <-- R            sends    c
///     P:  s1 = k1 + c*x1
///     P:  s2 = k2 + c*x2     sends    s1, s2
/// ```
///
/// The verifier asserts: `g1^s1 g2^s2 == A * (y^c)`
///
/// notation: (P)rover (V)erifier (R)andom
///
/// - Parameters:
///   - y: The public commitment (g1^x1 * g2^x2)
///   - g1: First generator point
///   - g2: Second generator point
///   - A: The commitment (g1^k1 * g2^k2)
///   - c: The challenge value
///   - s1: First response value (k1 + c*x1)
///   - s2: Second response value (k2 + c*x2)
/// - Returns: True if the proof verification succeeds
public func poe2VerifyInternal(
  y: ProjectivePoint,
  g1: ProjectivePoint,
  g2: ProjectivePoint,
  A: ProjectivePoint,
  c: BigInt,
  s1: BigInt,
  s2: BigInt
) -> Bool {
  // Note: g1 and g2 are parameters, not always fixed generators
  let lhs = g1.multiplyUnsafe(s1).add(g2.multiplyUnsafe(s2))
  let rhs = A.add(y.multiplyUnsafe(c))
  return lhs.equals(rhs)
}

// MARK: - Proving

/// Generates a Proof of Exponent 2 (POE2) for knowledge of discrete logarithms `x1`, `x2`
/// such that `y = g1^x1 * g2^x2`.
///
/// - Parameters:
///   - x1: The first secret exponent
///   - x2: The second secret exponent
///   - g1: First generator point
///   - g2: Second generator point
///   - prefix: Prefix for challenge computation
/// - Returns: The public inputs and generated proof
public func poe2Prove(
  x1: BigInt,
  x2: BigInt,
  g1: ProjectivePoint,
  g2: ProjectivePoint,
  prefix: BigInt
) -> (inputs: Poe2Inputs, proof: Poe2ProofWithPrefix) {
  // Note: g1 and g2 are parameters, not always fixed generators
  let y = g1.multiply(x1).add(g2.multiply(x2))
  let inputs = Poe2Inputs(y: y, g1: g1, g2: g2)

  let k1 = generateRandom()
  let k2 = generateRandom()
  let A = g1.multiplyUnsafe(k1).add(g2.multiplyUnsafe(k2))
  let c = computeChallenge(prefix: prefix, commitments: [A])
  let s1 = computeS(k: k1, x: x1, c: c)
  let s2 = computeS(k: k2, x: x2, c: c)

  let proof = Poe2ProofWithPrefix(A: A, prefix: prefix, s1: s1, s2: s2)

  return (inputs, proof)
}
