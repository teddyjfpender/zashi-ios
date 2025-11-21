import Foundation
import BigInt

// MARK: - Types

public struct BitInputs {
  public let V: ProjectivePoint
  public let g1: ProjectivePoint
  public let g2: ProjectivePoint

  public init(V: ProjectivePoint, g1: ProjectivePoint, g2: ProjectivePoint) {
    self.V = V
    self.g1 = g1
    self.g2 = g2
  }
}

public struct BitProof {
  public let A0: ProjectivePoint
  public let A1: ProjectivePoint
  public let c: BigInt
  public let c0: BigInt
  public let s0: BigInt
  public let s1: BigInt

  public init(A0: ProjectivePoint, A1: ProjectivePoint, c: BigInt, c0: BigInt, s0: BigInt, s1: BigInt) {
    self.A0 = A0
    self.A1 = A1
    self.c = c
    self.c0 = c0
    self.s0 = s0
    self.s1 = s1
  }
}

public struct BitProofWithPrefix {
  public let A0: ProjectivePoint
  public let A1: ProjectivePoint
  public let prefix: BigInt
  public let c0: BigInt
  public let s0: BigInt
  public let s1: BigInt

  public init(A0: ProjectivePoint, A1: ProjectivePoint, prefix: BigInt, c0: BigInt, s0: BigInt, s1: BigInt) {
    self.A0 = A0
    self.A1 = A1
    self.prefix = prefix
    self.c0 = c0
    self.s0 = s0
    self.s1 = s1
  }
}

// MARK: - Verification

/// Verifies a bit proof with explicit challenge.
/// - Parameters:
///   - inputs: The public inputs containing V, g1, g2
///   - proof: The proof containing A0, A1, c, c0, s0, s1
/// - Returns: True if the proof is valid, false otherwise
public func bitVerify(inputs: BitInputs, proof: BitProof) -> Bool {
  return bitVerifyInternal(
    V: inputs.V,
    g1: inputs.g1,
    g2: inputs.g2,
    A0: proof.A0,
    A1: proof.A1,
    c: proof.c,
    c0: proof.c0,
    s0: proof.s0,
    s1: proof.s1
  )
}

/// Verifies a bit proof with challenge computed from prefix.
/// - Parameters:
///   - inputs: The public inputs containing V, g1, g2
///   - proof: The proof containing A0, A1, prefix, c0, s0, s1
/// - Returns: True if the proof is valid, false otherwise
public func bitVerifyWithPrefix(inputs: BitInputs, proof: BitProofWithPrefix) -> Bool {
  let c = computeChallenge(prefix: proof.prefix, commitments: [proof.A0, proof.A1])
  return bitVerifyInternal(
    V: inputs.V,
    g1: inputs.g1,
    g2: inputs.g2,
    A0: proof.A0,
    A1: proof.A1,
    c: c,
    c0: proof.c0,
    s0: proof.s0,
    s1: proof.s1
  )
}

/// Proof of Bit: verifies that a commited `V = g^b h^r` is the ciphertext of either `b=0 OR b=1`.
/// If `b=0` then `V = h^r` and a proof of exponet for `r` is enough. If `b=1` then `V/g = h^r`
/// can be also proven with a POE. This is combined in a `OR` statement and the protocol can
/// validate that one of the cases is valid without leaking which one is the valid one.
///
/// EC_MUL: 4;
/// EC_ADD: 3
///
/// - Parameters:
///   - V: The commitment (g1^b * g2^r)
///   - g1: First generator point (for bit value)
///   - g2: Second generator point (for randomness)
///   - A0: Commitment for bit=0 case
///   - A1: Commitment for bit=1 case
///   - c: Challenge value
///   - c0: Sub-challenge for bit=0 case
///   - s0: Response for bit=0 case
///   - s1: Response for bit=1 case
/// - Returns: True if verification succeeds for either bit=0 or bit=1
public func bitVerifyInternal(
  V: ProjectivePoint,
  g1: ProjectivePoint,
  g2: ProjectivePoint,
  A0: ProjectivePoint,
  A1: ProjectivePoint,
  c: BigInt,
  c0: BigInt,
  s0: BigInt,
  s1: BigInt
) -> Bool {
  // Compute c1 from c and c0 using XOR
  let c1 = c ^ c0

  // Verify bit=0 case: V = g2^r
  if !poeVerifyInternal(y: V, g: g2, A: A0, c: c0, s: s0) {
    return false
  }

  // Verify bit=1 case: V - g1 = g2^r
  let V1 = V.subtract(g1)
  if !poeVerifyInternal(y: V1, g: g2, A: A1, c: c1, s: s1) {
    return false
  }

  return true
}

// MARK: - Helper Functions

/// Generates a valid transcript for a proof of exponent protocol with statement `y` and base `gen`,
/// simulating the challenge `c` and the response `s` and then deducing the correct commitment `A`
/// for the verifier.
///
/// - Parameters:
///   - y: Statement to prove. Note that we actually don't know `x` such that `y = gen^x`
///   - gen: Generator point
/// - Returns: Simulated proof components (A, c, s)
private func simulatePOE(y: ProjectivePoint, gen: ProjectivePoint) -> (A: ProjectivePoint, c: BigInt, s: BigInt) {
  let s = generateRandom()
  let c = generateRandom()
  // A = gen^s - y^c (computed as gen^s + y^(-c))
  let A = gen.multiply(s).subtract(y.multiplyUnsafe(c))
  return (A, c, s)
}

/// Proves bit=0
private func proveBit0(random: BigInt, g1: ProjectivePoint, g2: ProjectivePoint, prefix: BigInt) -> (inputs: BitInputs, proof: BitProofWithPrefix) {
  // V = g2^random (bit=0 means no g1 component)
  let V = g2.multiply(random)
  let inputs = BitInputs(V: V, g1: g1, g2: g2)

  // Simulate the bit=1 case (false branch)
  let V1 = V.subtract(g1)
  let simulated = simulatePOE(y: V1, gen: g2)
  let A1 = simulated.A
  let c1 = simulated.c
  let s1 = simulated.s

  // Real proof for bit=0 case
  let k = generateRandom()
  let A0 = g2.multiply(k)

  // Compute challenge
  let c = computeChallenge(prefix: prefix, commitments: [A0, A1])

  // Compute c0 from c and c1
  let c0 = c ^ c1
  let s0 = computeS(k: k, x: random, c: c0)

  let proof = BitProofWithPrefix(A0: A0, A1: A1, prefix: prefix, c0: c0, s0: s0, s1: s1)
  return (inputs, proof)
}

/// Proves bit=1
private func proveBit1(random: BigInt, g1: ProjectivePoint, g2: ProjectivePoint, prefix: BigInt) -> (inputs: BitInputs, proof: BitProofWithPrefix) {
  // V = g1 + g2^random (bit=1 means g1 component present)
  let V = g1.add(g2.multiply(random))
  let inputs = BitInputs(V: V, g1: g1, g2: g2)

  // Simulate the bit=0 case (false branch)
  let V0 = V
  let simulated = simulatePOE(y: V0, gen: g2)
  let A0 = simulated.A
  let c0 = simulated.c
  let s0 = simulated.s

  // Real proof for bit=1 case
  let k = generateRandom()
  let A1 = g2.multiply(k)

  // Compute challenge
  let c = computeChallenge(prefix: prefix, commitments: [A0, A1])

  // Compute c1 from c and c0
  let c1 = c ^ c0
  let s1 = computeS(k: k, x: random, c: c1)

  let proof = BitProofWithPrefix(A0: A0, A1: A1, prefix: prefix, c0: c0, s0: s0, s1: s1)
  return (inputs, proof)
}

// MARK: - Proving

/// Proof of Bit: generates a proof that `V = g^b h^r` is the ciphertext of either `b=0 OR b=1`.
/// If `b=0` then `V = h^r` and a proof of exponet for `r` is enough. If `b=1` then `V/g = h^r`
/// can be also proven with a POE. This is combined in a `OR` statement and the protocol can
/// validate that one of the cases is valid without leaking which one is the valid one.
///
/// - Parameters:
///   - bit: The bit value being proven (0 or 1)
///   - random: The randomness used in the commitment
///   - g1: First generator point (for bit value)
///   - g2: Second generator point (for randomness)
///   - prefix: Prefix for challenge computation
/// - Returns: The public inputs and generated proof
public func bitProve(bit: Int, random: BigInt, g1: ProjectivePoint, g2: ProjectivePoint, prefix: BigInt) -> (inputs: BitInputs, proof: BitProofWithPrefix) {
  return bit == 0 ? proveBit0(random: random, g1: g1, g2: g2, prefix: prefix)
                  : proveBit1(random: random, g1: g1, g2: g2, prefix: prefix)
}
