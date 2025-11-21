import Foundation
import BigInt
import SHE

// MARK: - Constants

/// Cairo string 'audit' = 418581342580
/// Reference: typescript-reference/tongo-sdk/src/provers/audit.ts:8
public let AUDIT_CAIRO_STRING = BigInt(418581342580)

// MARK: - Types

/// Public inputs for audit operation verifier
/// Reference: typescript-reference/tongo-sdk/src/provers/audit.ts:10-23
public struct InputsAudit: Equatable, Sendable {
    public let y: ProjectivePoint
    public let storedBalance: CipherBalance
    public let auditorPubKey: ProjectivePoint
    public let auditedBalance: CipherBalance

    public init(
        y: ProjectivePoint,
        storedBalance: CipherBalance,
        auditorPubKey: ProjectivePoint,
        auditedBalance: CipherBalance
    ) {
        self.y = y
        self.storedBalance = storedBalance
        self.auditorPubKey = auditorPubKey
        self.auditedBalance = auditedBalance
    }
}

/// Proof of audit declaration
/// Reference: typescript-reference/tongo-sdk/src/provers/audit.ts:25-44
public struct ProofOfAudit: Equatable, Sendable {
    public let Ax: ProjectivePoint
    public let AL0: ProjectivePoint
    public let AL1: ProjectivePoint
    public let AR1: ProjectivePoint
    public let sx: BigInt
    public let sr: BigInt
    public let sb: BigInt

    public init(
        Ax: ProjectivePoint,
        AL0: ProjectivePoint,
        AL1: ProjectivePoint,
        AR1: ProjectivePoint,
        sx: BigInt,
        sr: BigInt,
        sb: BigInt
    ) {
        self.Ax = Ax
        self.AL0 = AL0
        self.AL1 = AL1
        self.AR1 = AR1
        self.sx = sx
        self.sr = sr
        self.sb = sb
    }
}

/// Result of audit proof generation
public struct AuditProofResult: Equatable, Sendable {
    public let inputs: InputsAudit
    public let proof: ProofOfAudit

    public init(inputs: InputsAudit, proof: ProofOfAudit) {
        self.inputs = inputs
        self.proof = proof
    }
}

// MARK: - Proof Generation

/// Generates an audit declaration proof
/// Reference: typescript-reference/tongo-sdk/src/provers/audit.ts:46-83
///
/// Proves:
/// - The caller knows the private key of the Tongo account
/// - The provided encryption is a valid encryption for the auditor key
/// - The provided encryption encrypts the same amount as the current balance
///
/// - Parameters:
///   - privateKey: User's private key
///   - initialBalance: Current balance (for verification)
///   - initialCipherBalance: Current encrypted balance (L0, R0)
///   - auditorPubKey: Auditor's public key
/// - Returns: Proof result with inputs and proof
/// - Throws: TongoError.invalidStoredBalance if balance doesn't match ciphertext
public func proveAudit(
    privateKey: BigInt,
    initialBalance: BigInt,
    initialCipherBalance: CipherBalance,
    auditorPubKey: ProjectivePoint
) throws -> AuditProofResult {
    let x = privateKey
    let y = GENERATOR.multiply(x)
    let L0 = initialCipherBalance.L
    let R0 = initialCipherBalance.R

    // Verify that storedBalance is an encryption of the balance amount
    // g^b = L0 - R0^x
    let gB = L0.subtract(R0.multiplyUnsafe(x))
    let expected = GENERATOR.multiply(initialBalance)

    guard gB == expected else {
        throw TongoError.invalidStoredBalance
    }

    // Generate random nonce for auditor encryption
    let r = generateRandom()

    // Create audited balance: encrypt same balance under auditor's key
    let auditedBalance = createCipherBalance(
        y: auditorPubKey,
        amount: initialBalance,
        random: r
    )

    // Use SameEncryptionUnknownRandom protocol to prove both encrypt same balance
    // (L0, R0) encrypts balance under y (random unknown)
    // (L_audit, R_audit) encrypts balance under auditorPubKey (random r known)
    let result = try sameEncryptionUnknownRandomProve(
        g: GENERATOR,
        secret1: x,
        y2: auditorPubKey,
        L1: L0,
        R1: R0,
        message: initialBalance,
        random2: r,
        prefix: AUDIT_CAIRO_STRING
    )

    // Map SameEncryptionUnknownRandom proof to Audit proof format
    // Note: TypeScript uses AL0, but SHE library calls it AL1
    let proof = ProofOfAudit(
        Ax: result.proof.Ax,
        AL0: result.proof.AL1,  // First encryption commitment
        AL1: result.proof.AL2,  // Second encryption commitment (auditor)
        AR1: result.proof.AR2,  // Second encryption R commitment
        sx: result.proof.sx,
        sr: result.proof.sr2,   // Randomness for second encryption
        sb: result.proof.sb
    )

    let inputs = InputsAudit(
        y: y,
        storedBalance: initialCipherBalance,
        auditorPubKey: auditorPubKey,
        auditedBalance: auditedBalance
    )

    return AuditProofResult(inputs: inputs, proof: proof)
}

// MARK: - Verification

/// Verifies an audit declaration proof
/// Reference: typescript-reference/tongo-sdk/src/provers/audit.ts:85-120
///
/// Validates:
/// - The caller knows the private key of the Tongo account (POE)
/// - The stored balance encrypts the declared amount (POE2)
/// - The audited balance encrypts the same amount (ElGamal verification)
///
/// - Parameters:
///   - inputs: The audit operation inputs
///   - proof: The proof to verify
/// - Returns: True if proof is valid, false otherwise
/// - Throws: TongoError.proofVerificationFailed if proof is invalid
public func verifyAudit(
    inputs: InputsAudit,
    proof: ProofOfAudit
) throws -> Bool {
    // Compute challenge from commitments
    let c = computeChallenge(
        prefix: AUDIT_CAIRO_STRING,
        commitments: [proof.Ax, proof.AL0, proof.AL1, proof.AR1]
    )

    let L0 = inputs.storedBalance.L
    let R0 = inputs.storedBalance.R
    let LAudit = inputs.auditedBalance.L
    let RAudit = inputs.auditedBalance.R

    // Verify using SameEncryptionUnknownRandom verification
    let valid = sameEncryptionUnknownRandomVerifyInternal(
        L1: L0,
        R1: R0,
        L2: LAudit,
        R2: RAudit,
        g: GENERATOR,
        y1: inputs.y,
        y2: inputs.auditorPubKey,
        Ax: proof.Ax,
        AL1: proof.AL0,  // First encryption commitment
        AL2: proof.AL1,  // Second encryption commitment
        AR2: proof.AR1,
        c: c,
        sb: proof.sb,
        sx: proof.sx,
        sr2: proof.sr
    )

    guard valid else {
        throw TongoError.proofVerificationFailed
    }

    return true
}

// MARK: - Serialization


extension ProofOfAudit {
    public func toSerializable() -> [String: Any] {
        return [
            "Ax": ["x": Ax.toAffine().x.description, "y": Ax.toAffine().y.description],
            "AL0": ["x": AL0.toAffine().x.description, "y": AL0.toAffine().y.description],
            "AL1": ["x": AL1.toAffine().x.description, "y": AL1.toAffine().y.description],
            "AR1": ["x": AR1.toAffine().x.description, "y": AR1.toAffine().y.description],
            "sx": sx.description,
            "sr": sr.description,
            "sb": sb.description
        ]
    }
}
