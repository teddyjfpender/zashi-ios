import Foundation
import BigInt

// MARK: - Types

public struct SameEncryptionUnknownRandomInputs {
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

public struct SameEncryptionUnknownRandomProof {
  public let Ax: ProjectivePoint
  public let AL1: ProjectivePoint
  public let AL2: ProjectivePoint
  public let AR2: ProjectivePoint
  public let c: BigInt
  public let sb: BigInt
  public let sx: BigInt
  public let sr2: BigInt

  public init(Ax: ProjectivePoint, AL1: ProjectivePoint, AL2: ProjectivePoint, AR2: ProjectivePoint, c: BigInt, sb: BigInt, sx: BigInt, sr2: BigInt) {
    self.Ax = Ax
    self.AL1 = AL1
    self.AL2 = AL2
    self.AR2 = AR2
    self.c = c
    self.sb = sb
    self.sx = sx
    self.sr2 = sr2
  }
}

public struct SameEncryptionUnknownRandomProofWithPrefix {
  public let Ax: ProjectivePoint
  public let AL1: ProjectivePoint
  public let AL2: ProjectivePoint
  public let AR2: ProjectivePoint
  public let prefix: BigInt
  public let sb: BigInt
  public let sx: BigInt
  public let sr2: BigInt

  public init(Ax: ProjectivePoint, AL1: ProjectivePoint, AL2: ProjectivePoint, AR2: ProjectivePoint, prefix: BigInt, sb: BigInt, sx: BigInt, sr2: BigInt) {
    self.Ax = Ax
    self.AL1 = AL1
    self.AL2 = AL2
    self.AR2 = AR2
    self.prefix = prefix
    self.sb = sb
    self.sx = sx
    self.sr2 = sr2
  }
}

// MARK: - Verification

/// Verifies a same encryption unknown random proof with explicit challenge.
/// - Parameters:
///   - inputs: The public inputs containing L1, R1, L2, R2, g, y1, y2
///   - proof: The proof containing Ax, AL1, AL2, AR2, c, sb, sx, sr2
/// - Returns: True if the proof is valid, false otherwise
public func sameEncryptionUnknownRandomVerify(
  inputs: SameEncryptionUnknownRandomInputs,
  proof: SameEncryptionUnknownRandomProof
) -> Bool {
  return sameEncryptionUnknownRandomVerifyInternal(
    L1: inputs.L1,
    R1: inputs.R1,
    L2: inputs.L2,
    R2: inputs.R2,
    g: inputs.g,
    y1: inputs.y1,
    y2: inputs.y2,
    Ax: proof.Ax,
    AL1: proof.AL1,
    AL2: proof.AL2,
    AR2: proof.AR2,
    c: proof.c,
    sb: proof.sb,
    sx: proof.sx,
    sr2: proof.sr2
  )
}

/// Verifies a same encryption unknown random proof with challenge computed from prefix.
/// - Parameters:
///   - inputs: The public inputs containing L1, R1, L2, R2, g, y1, y2
///   - proof: The proof containing Ax, AL1, AL2, AR2, prefix, sb, sx, sr2
/// - Returns: True if the proof is valid, false otherwise
public func sameEncryptionUnknownRandomVerifyWithPrefix(
  inputs: SameEncryptionUnknownRandomInputs,
  proof: SameEncryptionUnknownRandomProofWithPrefix
) -> Bool {
  let c = computeChallenge(prefix: proof.prefix, commitments: [proof.Ax, proof.AL1, proof.AL2, proof.AR2])
  return sameEncryptionUnknownRandomVerifyInternal(
    L1: inputs.L1,
    R1: inputs.R1,
    L2: inputs.L2,
    R2: inputs.R2,
    g: inputs.g,
    y1: inputs.y1,
    y2: inputs.y2,
    Ax: proof.Ax,
    AL1: proof.AL1,
    AL2: proof.AL2,
    AR2: proof.AR2,
    c: c,
    sb: proof.sb,
    sx: proof.sx,
    sr2: proof.sr2
  )
}

/// Verifies that two encryptions for two keys are valid and that they are encrypting the same
/// amount `b`. For this proof, the prover knows only one of the randoms values and knows the secret
/// of the public key that does not know the random for.
/// Let `(L1, R1) = (g^b y^_r, g^_r)`, `_r` is unknown to the prover. The prover can decrypt `b`
/// with the knowledge of `x`.
/// By showing that `L1 = g^b R^x` whe can prove that the ElGamal encryption indeed encrypts `b`.
/// The protocol runs as follows
///
/// ```
///     P:  kx, kb, kr <-- R     sends    Ax=g^kx, AL1 = g^kb R^kx, AL2 = g^kb y2^kr, AR2 = g^kr
///     V:  c <-- R              sends    c
///     P:  sx = k + c*x         sends    s
///     P:  sb = kb + c*b        sends    sb
///     P:  sr = kr + c*r        sends    sr
/// ```
///
/// The verifier asserts:
///
/// - `g^sx == Ax * (y^c)          [poe]`
///
/// - `g^sb R1^sx == AL1 * (L1^c)  [poe2]`
///
/// - `verifyElGamal for (L2,R2)`
///
/// notation: (P)rover (V)erifier (R)andom
///
/// EC_MUL: 10;
/// EC_ADD: 6
///
/// - Parameters:
///   - L1: Left component of first ElGamal ciphertext (unknown random)
///   - R1: Right component of first ElGamal ciphertext (unknown random)
///   - L2: Left component of second ElGamal ciphertext (known random)
///   - R2: Right component of second ElGamal ciphertext (known random)
///   - g: Generator point
///   - y1: First public key (secret known to prover)
///   - y2: Second public key
///   - Ax: Commitment for secret key
///   - AL1: Left commitment for first encryption
///   - AL2: Left commitment for second encryption
///   - AR2: Right commitment for second encryption
///   - c: Challenge value
///   - sb: Response for message
///   - sx: Response for secret key
///   - sr2: Response for second randomness
/// - Returns: True if verification succeeds, false if POE, POE2, or ElGamal verification fails
public func sameEncryptionUnknownRandomVerifyInternal(
  L1: ProjectivePoint,
  R1: ProjectivePoint,
  L2: ProjectivePoint,
  R2: ProjectivePoint,
  g: ProjectivePoint,
  y1: ProjectivePoint,
  y2: ProjectivePoint,
  Ax: ProjectivePoint,
  AL1: ProjectivePoint,
  AL2: ProjectivePoint,
  AR2: ProjectivePoint,
  c: BigInt,
  sb: BigInt,
  sx: BigInt,
  sr2: BigInt
) -> Bool {
  // Verify POE: g^sx == Ax * y1^c
  if !poeVerifyInternal(y: y1, g: g, A: Ax, c: c, s: sx) {
    return false
  }

  // Verify POE2: g^sb * R1^sx == AL1 * L1^c
  if !poe2VerifyInternal(y: L1, g1: g, g2: R1, A: AL1, c: c, s1: sb, s2: sx) {
    return false
  }

  // Verify ElGamal: for (L2, R2)
  if !elGamalVerifyInternal(L: L2, R: R2, g1: g, g2: y2, AL: AL2, AR: AR2, c: c, sb: sb, sr: sr2) {
    return false
  }

  return true
}

// MARK: - Proving

/// Generates a proof of two encryptions for two keys that are valid and that they are encrypting the
/// same amount `b`. For this proof, the prover knows only one of the randoms values and knows the
/// secret of the public key that does not know the random for. Let `(L1, R1) = (g^b y^_r, g^_r)`,
/// `_r` is unknown to the prover. The prover can decrypt `b` with the knowledge of `x`. By showing
/// that `L1 = g^b R^x` they can prove that the ElGamal encryption indeed encrypts `b`.
///
/// The protocol runs as follows
///
/// ```
///     P:  kx, kb, kr <-- R     sends    Ax=g^kx, AL1 = g^kb R^kx, AL2 = g^kb y2^kr, AR2 = g^kr
///     V:  c <-- R              sends    c
///     P:  sx = k + c*x         sends    s
///     P:  sb = kb + c*b        sends    sb
///     P:  sr = kr + c*r        sends    sr
/// ```
///
/// The verifier asserts:
///
/// - `g^sx == Ax * (y^c)          [poe]`
///
/// - `g^sb R1^sx == AL1 * (L1^c)  [poe2]`
///
/// - `verifyElGamal for (L2,R2)`
///
/// notation: (P)rover (V)erifier (R)andom
///
/// - Parameters:
///   - g: Generator point
///   - secret1: Secret key for first public key (y1 = g^secret1)
///   - y2: Second public key
///   - L1: Left component of first ciphertext (unknown random)
///   - R1: Right component of first ciphertext (unknown random)
///   - message: The message being encrypted in both ciphertexts
///   - random2: Randomness for second encryption
///   - prefix: Prefix for challenge computation
/// - Returns: The public inputs and generated proof
/// - Throws: PreconditionError if (L1, R1) is not a valid encryption of message under the derived public key
public func sameEncryptionUnknownRandomProve(
  g: ProjectivePoint,
  secret1: BigInt,
  y2: ProjectivePoint,
  L1: ProjectivePoint,
  R1: ProjectivePoint,
  message: BigInt,
  random2: BigInt,
  prefix: BigInt
) throws -> (inputs: SameEncryptionUnknownRandomInputs, proof: SameEncryptionUnknownRandomProofWithPrefix) {
  let y1 = g.multiply(secret1)

  // Validate that (L1, R1) is a valid encryption of message under y1
  // L1 = g^message + R1^secret1
  let gMessage = L1.subtract(R1.multiply(secret1))
  if !gMessage.equals(g.multiply(message)) {
    throw PreconditionError(
      "The provided ciphertext (L1, R1) does not encrypt the specified message under the derived public key"
    )
  }

  // Create second ElGamal ciphertext: (L2, R2) = (g^message * y2^r2, g^r2)
  let L2 = g.multiply(message).add(y2.multiply(random2))
  let R2 = g.multiply(random2)

  let inputs = SameEncryptionUnknownRandomInputs(
    L1: L1, R1: R1, L2: L2, R2: R2,
    g: g, y1: y1, y2: y2
  )

  // Generate random nonces
  let kx1 = generateRandom()
  let kb = generateRandom()
  let kr2 = generateRandom()

  // Create commitments
  let Ax = g.multiply(kx1)
  let AL1 = g.multiply(kb).add(R1.multiply(kx1))

  let AL2 = g.multiply(kb).add(y2.multiply(kr2))
  let AR2 = g.multiply(kr2)

  // Compute challenge
  let c = computeChallenge(prefix: prefix, commitments: [Ax, AL1, AL2, AR2])

  // Compute responses
  let sx = computeS(k: kx1, x: secret1, c: c)
  let sb = computeS(k: kb, x: message, c: c)
  let sr2 = computeS(k: kr2, x: random2, c: c)

  let proof = SameEncryptionUnknownRandomProofWithPrefix(
    Ax: Ax, AL1: AL1, AL2: AL2, AR2: AR2,
    prefix: prefix,
    sb: sb, sx: sx, sr2: sr2
  )

  return (inputs, proof)
}
