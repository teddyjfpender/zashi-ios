import Foundation
import BigInt

// MARK: - Types

public struct ElGamalInputs {
  public let L: ProjectivePoint
  public let R: ProjectivePoint
  public let g1: ProjectivePoint
  public let g2: ProjectivePoint

  public init(L: ProjectivePoint, R: ProjectivePoint, g1: ProjectivePoint, g2: ProjectivePoint) {
    self.L = L
    self.R = R
    self.g1 = g1
    self.g2 = g2
  }
}

public struct ElGamalProof {
  public let AL: ProjectivePoint
  public let AR: ProjectivePoint
  public let c: BigInt
  public let sb: BigInt
  public let sr: BigInt

  public init(AL: ProjectivePoint, AR: ProjectivePoint, c: BigInt, sb: BigInt, sr: BigInt) {
    self.AL = AL
    self.AR = AR
    self.c = c
    self.sb = sb
    self.sr = sr
  }
}

public struct ElGamalProofWithPrefix {
  public let AL: ProjectivePoint
  public let AR: ProjectivePoint
  public let prefix: BigInt
  public let sb: BigInt
  public let sr: BigInt

  public init(AL: ProjectivePoint, AR: ProjectivePoint, prefix: BigInt, sb: BigInt, sr: BigInt) {
    self.AL = AL
    self.AR = AR
    self.prefix = prefix
    self.sb = sb
    self.sr = sr
  }
}

// MARK: - Verification

/// Verifies an ElGamal proof with explicit challenge.
/// - Parameters:
///   - inputs: The public inputs containing L, R, g1, g2
///   - proof: The proof containing AL, AR, c, sb, sr
/// - Returns: True if the proof is valid, false otherwise
public func elGamalVerify(inputs: ElGamalInputs, proof: ElGamalProof) -> Bool {
  return elGamalVerifyInternal(
    L: inputs.L,
    R: inputs.R,
    g1: inputs.g1,
    g2: inputs.g2,
    AL: proof.AL,
    AR: proof.AR,
    c: proof.c,
    sb: proof.sb,
    sr: proof.sr
  )
}

/// Verifies an ElGamal proof with challenge computed from prefix.
/// - Parameters:
///   - inputs: The public inputs containing L, R, g1, g2
///   - proof: The proof containing AL, AR, prefix, sb, sr
/// - Returns: True if the proof is valid, false otherwise
public func elGamalVerifyWithPrefix(inputs: ElGamalInputs, proof: ElGamalProofWithPrefix) -> Bool {
  let c = computeChallenge(prefix: proof.prefix, commitments: [proof.AL, proof.AR])
  return elGamalVerifyInternal(
    L: inputs.L,
    R: inputs.R,
    g1: inputs.g1,
    g2: inputs.g2,
    AL: proof.AL,
    AR: proof.AR,
    c: c,
    sb: proof.sb,
    sr: proof.sr
  )
}

/// Verifies that a pair of EC points is a well formed ElGamal encryption of the form
/// `(L, R) = (g1^b g2^r , g1^r)`
///
/// The sigma protocol consists of a coupled POE and POE2 and runs as follows:
/// ```
///     P:  kb,kr <-- R        sends    AL = g1^kb g2^kr, AR=g1^kr
///     V:  c <-- R            sends    c
///     P:  sb = kb + c*b
///     P:  sr = kr + c*r      sends sb, sr
/// ```
///
/// The verifier asserts:
/// - `g1^sr       == AR * (R^c)   [poe]`
/// - `g1^sb g2^sr == AL * (L^c)   [poe2]`
///
/// notation: (P)rover (V)erifier (R)andom
///
/// - Parameters:
///   - L: Left component of ElGamal ciphertext (g1^b * g2^r)
///   - R: Right component of ElGamal ciphertext (g1^r)
///   - g1: First generator point
///   - g2: Second generator point
///   - AL: Left commitment (g1^kb * g2^kr)
///   - AR: Right commitment (g1^kr)
///   - c: Challenge value
///   - sb: Response for message (kb + c*b)
///   - sr: Response for randomness (kr + c*r)
/// - Returns: True if verification succeeds, false if POE or POE2 verification fails
public func elGamalVerifyInternal(
  L: ProjectivePoint,
  R: ProjectivePoint,
  g1: ProjectivePoint,
  g2: ProjectivePoint,
  AL: ProjectivePoint,
  AR: ProjectivePoint,
  c: BigInt,
  sb: BigInt,
  sr: BigInt
) -> Bool {
  // Verify POE: g1^sr == AR * (R^c)
  if !poeVerifyInternal(y: R, g: g1, A: AR, c: c, s: sr) {
    return false
  }

  // Verify POE2: g1^sb g2^sr == AL * (L^c)
  if !poe2VerifyInternal(y: L, g1: g1, g2: g2, A: AL, c: c, s1: sb, s2: sr) {
    return false
  }

  return true
}

// MARK: - Proving

/// Generates an ElGamal ciphertext of form `(L, R)` that encrypts the given
/// message `b` and a zero-knowledge proof that `(L, R) = (g1^b g2^r , g1^r)`
///
/// - Parameters:
///   - message: The message being encrypted (b)
///   - random: The randomness used in encryption (r)
///   - g1: First generator point
///   - g2: Second generator point
///   - prefix: Prefix for challenge computation
/// - Returns: The public inputs and generated proof
public func elGamalProve(
  message: BigInt,
  random: BigInt,
  g1: ProjectivePoint,
  g2: ProjectivePoint,
  prefix: BigInt
) -> (inputs: ElGamalInputs, proof: ElGamalProofWithPrefix) {
  // Encrypt: L = g1^b * g2^r, R = g1^r
  // Note: g1 and g2 are parameters, not always fixed generators
  let L = g1.multiply(message).add(g2.multiplyUnsafe(random))
  let R = g1.multiplyUnsafe(random)

  // Generate random nonces
  let kb = generateRandom()
  let kr = generateRandom()

  // Compute commitments
  let AL = g1.multiply(kb).add(g2.multiply(kr))
  let AR = g1.multiply(kr)

  // Compute challenge
  let c = computeChallenge(prefix: prefix, commitments: [AL, AR])

  // Compute responses
  let sr = computeS(k: kr, x: random, c: c)
  let sb = computeS(k: kb, x: message, c: c)

  let inputs = ElGamalInputs(L: L, R: R, g1: g1, g2: g2)
  let proof = ElGamalProofWithPrefix(AL: AL, AR: AR, prefix: prefix, sb: sb, sr: sr)

  return (inputs, proof)
}
