import Foundation
import BigInt

// MARK: - Types

public struct SameEncryptionInputs {
  public let L1: ProjectivePoint
  public let R1: ProjectivePoint
  public let L2: ProjectivePoint
  public let R2: ProjectivePoint
  public let g: ProjectivePoint
  public let y1: ProjectivePoint
  public let y2: ProjectivePoint

  public init(L1: ProjectivePoint, R1: ProjectivePoint, L2: ProjectivePoint, R2: ProjectivePoint, g: ProjectivePoint, y1: ProjectivePoint, y2: ProjectivePoint) {
    self.L1 = L1
    self.R1 = R1
    self.L2 = L2
    self.R2 = R2
    self.g = g
    self.y1 = y1
    self.y2 = y2
  }
}

public struct SameEncryptionProof {
  public let AL1: ProjectivePoint
  public let AR1: ProjectivePoint
  public let AL2: ProjectivePoint
  public let AR2: ProjectivePoint
  public let c: BigInt
  public let sb: BigInt
  public let sr1: BigInt
  public let sr2: BigInt

  public init(AL1: ProjectivePoint, AR1: ProjectivePoint, AL2: ProjectivePoint, AR2: ProjectivePoint, c: BigInt, sb: BigInt, sr1: BigInt, sr2: BigInt) {
    self.AL1 = AL1
    self.AR1 = AR1
    self.AL2 = AL2
    self.AR2 = AR2
    self.c = c
    self.sb = sb
    self.sr1 = sr1
    self.sr2 = sr2
  }
}

public struct SameEncryptionProofWithPrefix {
  public let AL1: ProjectivePoint
  public let AR1: ProjectivePoint
  public let AL2: ProjectivePoint
  public let AR2: ProjectivePoint
  public let prefix: BigInt
  public let sb: BigInt
  public let sr1: BigInt
  public let sr2: BigInt

  public init(AL1: ProjectivePoint, AR1: ProjectivePoint, AL2: ProjectivePoint, AR2: ProjectivePoint, prefix: BigInt, sb: BigInt, sr1: BigInt, sr2: BigInt) {
    self.AL1 = AL1
    self.AR1 = AR1
    self.AL2 = AL2
    self.AR2 = AR2
    self.prefix = prefix
    self.sb = sb
    self.sr1 = sr1
    self.sr2 = sr2
  }
}

// MARK: - Verification

/// Verifies a same encryption proof with explicit challenge.
/// - Parameters:
///   - inputs: The public inputs containing L1, R1, L2, R2, g, y1, y2
///   - proof: The proof containing AL1, AR1, AL2, AR2, c, sb, sr1, sr2
/// - Returns: True if the proof is valid, false otherwise
public func sameEncryptionVerify(inputs: SameEncryptionInputs, proof: SameEncryptionProof) -> Bool {
  return sameEncryptionVerifyInternal(
    L1: inputs.L1,
    R1: inputs.R1,
    L2: inputs.L2,
    R2: inputs.R2,
    g: inputs.g,
    y1: inputs.y1,
    y2: inputs.y2,
    AL1: proof.AL1,
    AR1: proof.AR1,
    AL2: proof.AL2,
    AR2: proof.AR2,
    c: proof.c,
    sb: proof.sb,
    sr1: proof.sr1,
    sr2: proof.sr2
  )
}

/// Verifies a same encryption proof with challenge computed from prefix.
/// - Parameters:
///   - inputs: The public inputs containing L1, R1, L2, R2, g, y1, y2
///   - proof: The proof containing AL1, AR1, AL2, AR2, prefix, sb, sr1, sr2
/// - Returns: True if the proof is valid, false otherwise
public func sameEncryptionVerifyWithPrefix(inputs: SameEncryptionInputs, proof: SameEncryptionProofWithPrefix) -> Bool {
  let c = computeChallenge(prefix: proof.prefix, commitments: [proof.AL1, proof.AR1, proof.AL2, proof.AR2])
  return sameEncryptionVerifyInternal(
    L1: inputs.L1,
    R1: inputs.R1,
    L2: inputs.L2,
    R2: inputs.R2,
    g: inputs.g,
    y1: inputs.y1,
    y2: inputs.y2,
    AL1: proof.AL1,
    AR1: proof.AR1,
    AL2: proof.AL2,
    AR2: proof.AR2,
    c: c,
    sb: proof.sb,
    sr1: proof.sr1,
    sr2: proof.sr2
  )
}

/// Verifies that two encryptions for two different keys are valid and that they are encrypting the
/// same amount `b`. Note: We assume here that the two randoms `r1` and `r2` are known by the
/// prover.
/// This proof is just two proof of ElGamal encryption which both use the same value `sb`.
/// `(L1, R1) = (g^b y1^r1, g^r1)`,  `(L2, R2) = (g^b y2^r2, g^r2)`. The protocol runs as follows
///
/// ```
///     P:  kb, kr1, kr2 <-- R      sends    AL1=g^kb y1^kr1, AR1=g^kb, AL2=g^kb y2^kr2, AR2=g^kr2
///     V:          c  <-- R        sends    c
///     P:  sb  = kb  + c*b         sends    sb
///     P:  sr1 = kr1 + c*r1        sends    sr1
///     P:  sr2 = kr2 + c*r2        sends    sr2
/// ```
///
/// The verifier asserts:
///
///  - The correct encryption of `(L1,R1)`
///
///  - The correct encryption of `(L2,R2)`
///
/// notation: (P)rover (V)erifier (R)andom
///
/// EC_MUL: 10;
/// EC_ADD: 6
///
/// - Parameters:
///   - L1: Left component of first ElGamal ciphertext
///   - R1: Right component of first ElGamal ciphertext
///   - L2: Left component of second ElGamal ciphertext
///   - R2: Right component of second ElGamal ciphertext
///   - g: Generator point
///   - y1: First public key
///   - y2: Second public key
///   - AL1: First left commitment
///   - AR1: First right commitment
///   - AL2: Second left commitment
///   - AR2: Second right commitment
///   - c: Challenge value
///   - sb: Response for message
///   - sr1: Response for first randomness
///   - sr2: Response for second randomness
/// - Returns: True if verification succeeds, false if ElGamal verification fails
public func sameEncryptionVerifyInternal(
  L1: ProjectivePoint,
  R1: ProjectivePoint,
  L2: ProjectivePoint,
  R2: ProjectivePoint,
  g: ProjectivePoint,
  y1: ProjectivePoint,
  y2: ProjectivePoint,
  AL1: ProjectivePoint,
  AR1: ProjectivePoint,
  AL2: ProjectivePoint,
  AR2: ProjectivePoint,
  c: BigInt,
  sb: BigInt,
  sr1: BigInt,
  sr2: BigInt
) -> Bool {
  // Verify first ElGamal encryption
  if !elGamalVerifyInternal(L: L1, R: R1, g1: g, g2: y1, AL: AL1, AR: AR1, c: c, sb: sb, sr: sr1) {
    return false
  }

  // Verify second ElGamal encryption
  if !elGamalVerifyInternal(L: L2, R: R2, g1: g, g2: y2, AL: AL2, AR: AR2, c: c, sb: sb, sr: sr2) {
    return false
  }

  return true
}

// MARK: - Proving

/// Generates a proof that two encryptions for two different keys are valid and that
/// they are encrypting the same amount `b`. Note: We assume here that the two
/// randoms `r1` and `r2` are known by the prover.
/// This proof is just two proof of ElGamal encryption which both use the same value `sb`.
/// `(L1, R1) = (g^b y1^r1, g^r1)`,  `(L2, R2) = (g^b y2^r2, g^r2)`. The protocol runs as follows
///
/// ```
///     P:  kb, kr1, kr2 <-- R      sends    AL1=g^kb y1^kr1, AR1=g^kb, AL2=g^kb y2^kr2, AR2=g^kr2
///     V:          c  <-- R        sends    c
///     P:  sb  = kb  + c*b         sends    sb
///     P:  sr1 = kr1 + c*r1        sends    sr1
///     P:  sr2 = kr2 + c*r2        sends    sr2
/// ```
///
/// The verifier asserts:
///
///  - The correct encryption of `(L1,R1)`
///
///  - The correct encryption of `(L2,R2)`
///
/// notation: (P)rover (V)erifier (R)andom
///
/// - Parameters:
///   - g: Generator point
///   - y1: First public key
///   - y2: Second public key
///   - message: The message being encrypted
///   - random1: Randomness for first encryption
///   - random2: Randomness for second encryption
///   - prefix: Prefix for challenge computation
/// - Returns: The public inputs and generated proof
public func sameEncryptionProve(
  g: ProjectivePoint,
  y1: ProjectivePoint,
  y2: ProjectivePoint,
  message: BigInt,
  random1: BigInt,
  random2: BigInt,
  prefix: BigInt
) -> (inputs: SameEncryptionInputs, proof: SameEncryptionProofWithPrefix) {
  // Create first ElGamal ciphertext: (L1, R1) = (g^message * y1^r1, g^r1)
  let L1 = g.multiply(message).add(y1.multiply(random1))
  let R1 = g.multiply(random1)

  // Create second ElGamal ciphertext: (L2, R2) = (g^message * y2^r2, g^r2)
  let L2 = g.multiply(message).add(y2.multiply(random2))
  let R2 = g.multiply(random2)

  let inputs = SameEncryptionInputs(L1: L1, R1: R1, L2: L2, R2: R2, g: g, y1: y1, y2: y2)

  // Generate random nonces
  let kb = generateRandom()
  let kr1 = generateRandom()
  let kr2 = generateRandom()

  // Create commitments
  let AL1 = g.multiply(kb).add(y1.multiply(kr1))
  let AR1 = g.multiply(kr1)

  let AL2 = g.multiply(kb).add(y2.multiply(kr2))
  let AR2 = g.multiply(kr2)

  // Compute challenge
  let c = computeChallenge(prefix: prefix, commitments: [AL1, AR1, AL2, AR2])

  // Compute responses
  let sb = computeS(k: kb, x: message, c: c)
  let sr1 = computeS(k: kr1, x: random1, c: c)
  let sr2 = computeS(k: kr2, x: random2, c: c)

  let proof = SameEncryptionProofWithPrefix(
    AL1: AL1, AR1: AR1, AL2: AL2, AR2: AR2,
    prefix: prefix,
    sb: sb, sr1: sr1, sr2: sr2
  )

  return (inputs, proof)
}
