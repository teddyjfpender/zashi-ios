import Foundation
import BigInt
import SHE

// MARK: - Constants

/// Cairo string 'ragequit' = 8241982478457596276
/// Reference: typescript-reference/tongo-sdk/src/provers/ragequit.ts:10
public let RAGEQUIT_CAIRO_STRING = BigInt("8241982478457596276")

// MARK: - Types

/// Public inputs for ragequit operation verifier
/// Reference: typescript-reference/tongo-sdk/src/provers/ragequit.ts:22-29
public struct InputsRagequit: Equatable, Sendable {
    public let y: ProjectivePoint
    public let nonce: BigInt
    public let to: BigInt
    public let amount: BigInt
    public let currentBalance: CipherBalance
    public let prefixData: GeneralPrefixData

    public init(
        y: ProjectivePoint,
        nonce: BigInt,
        to: BigInt,
        amount: BigInt,
        currentBalance: CipherBalance,
        prefixData: GeneralPrefixData
    ) {
        self.y = y
        self.nonce = nonce
        self.to = to
        self.amount = amount
        self.currentBalance = currentBalance
        self.prefixData = prefixData
    }
}

/// Proof of ragequit operation
/// Reference: typescript-reference/tongo-sdk/src/provers/ragequit.ts:58-62
public struct ProofOfRagequit: Equatable, Sendable {
    public let Ax: ProjectivePoint
    public let AR: ProjectivePoint
    public let sx: BigInt

    public init(Ax: ProjectivePoint, AR: ProjectivePoint, sx: BigInt) {
        self.Ax = Ax
        self.AR = AR
        self.sx = sx
    }
}

/// Result of ragequit proof generation
public struct RagequitProofResult: Equatable, Sendable {
    public let inputs: InputsRagequit
    public let proof: ProofOfRagequit
    public let newBalance: CipherBalance

    public init(
        inputs: InputsRagequit,
        proof: ProofOfRagequit,
        newBalance: CipherBalance
    ) {
        self.inputs = inputs
        self.proof = proof
        self.newBalance = newBalance
    }
}

// MARK: - Helper Functions

/// Computes prefix for ragequit operation
/// Reference: typescript-reference/tongo-sdk/src/provers/ragequit.ts:36-49
private func prefixRagequit(_ inputs: InputsRagequit) -> BigInt {
    let affine = inputs.y.toAffine()
    let sequence: [BigInt] = [
        inputs.prefixData.chainId,
        inputs.prefixData.tongoAddress,
        RAGEQUIT_CAIRO_STRING,
        affine.x,
        affine.y,
        inputs.nonce,
        inputs.amount,
        inputs.to
    ]
    return computePrefix(sequence)
}

// MARK: - Proof Generation

/// Generates a ragequit operation proof
/// Reference: typescript-reference/tongo-sdk/src/provers/ragequit.ts:65-105
///
/// Proves:
/// - The caller knows the private key of the Tongo account (POE)
/// - The stored balance encrypts the claimed full amount (POE)
///
/// Ragequit withdraws the entire balance, so no range proof is needed.
///
/// - Parameters:
///   - privateKey: User's private key
///   - initialCipherBalance: Current encrypted balance
///   - nonce: Account nonce
///   - to: Destination Starknet address
///   - fullAmount: Total amount in the account (all will be withdrawn)
///   - prefixData: Chain ID and Tongo address
/// - Returns: Result containing inputs, proof, and new balance (zero)
/// - Throws: TongoError.invalidStoredBalance if balance doesn't match ciphertext
public func proveRagequit(
    privateKey: BigInt,
    initialCipherBalance: CipherBalance,
    nonce: BigInt,
    to: BigInt,
    fullAmount: BigInt,
    prefixData: GeneralPrefixData
) throws -> RagequitProofResult {
    let x = privateKey
    let y = GENERATOR.multiply(x)
    let L0 = initialCipherBalance.L
    let R0 = initialCipherBalance.R

    // Verify that storedBalance is an encryption of the full amount
    // g^b = L0 - R0^x
    let gB = L0.subtract(R0.multiplyUnsafe(x))
    let expected = GENERATOR.multiply(fullAmount)

    guard gB == expected else {
        throw TongoError.invalidStoredBalance
    }

    let inputs = InputsRagequit(
        y: y,
        nonce: nonce,
        to: to,
        amount: fullAmount,
        currentBalance: initialCipherBalance,
        prefixData: prefixData
    )

    let prefix = prefixRagequit(inputs)

    // Generate random nonce for commitment
    let kx = generateRandom()

    // Compute commitments
    let Ax = GENERATOR.multiply(kx)
    let AR = R0.multiplyUnsafe(kx)

    // Compute challenge
    let c = computeChallenge(prefix: prefix, commitments: [Ax, AR])

    // Compute response
    let sx = computeS(k: kx, x: x, c: c)

    let proof = ProofOfRagequit(
        Ax: Ax,
        AR: AR,
        sx: sx
    )

    // New balance is zero (encrypted as (g^0 * y^1, g^1))
    let newBalance = createCipherBalance(y: y, amount: BigInt(0), random: BigInt(1))

    return RagequitProofResult(
        inputs: inputs,
        proof: proof,
        newBalance: newBalance
    )
}

// MARK: - Verification

/// Verifies a ragequit operation proof
/// Reference: typescript-reference/tongo-sdk/src/provers/ragequit.ts:131-151
///
/// Validates:
/// - The caller knows the private key (POE)
/// - The stored balance encrypts the claimed amount (POE with Y = L - g*amount, G = R)
///
/// Protocol:
/// - Verify POE for y = g^x
/// - Verify POE for (L - g*amount) = R^x
///
/// Complexity:
/// - EC_MUL: 7
/// - EC_ADD: 5
///
/// - Parameters:
///   - inputs: The ragequit operation inputs
///   - proof: The proof to verify
/// - Returns: True if proof is valid
/// - Throws: TongoError.proofVerificationFailed if proof is invalid
public func verifyRagequit(
    inputs: InputsRagequit,
    proof: ProofOfRagequit
) throws -> Bool {
    let prefix = prefixRagequit(inputs)
    let c = computeChallenge(prefix: prefix, commitments: [proof.Ax, proof.AR])

    // 1. Verify POE: y = g^x
    let poeValid1 = poeVerifyInternal(
        y: inputs.y,
        g: GENERATOR,
        A: proof.Ax,
        c: c,
        s: proof.sx
    )
    guard poeValid1 else {
        throw TongoError.proofVerificationFailed
    }

    // 2. Verify POE: (L - g*amount) = R^x
    let L1 = inputs.currentBalance.L
    let R1 = inputs.currentBalance.R
    let L = L1.subtract(GENERATOR.multiply(inputs.amount))

    let poeValid2 = poeVerifyInternal(
        y: L,
        g: R1,
        A: proof.AR,
        c: c,
        s: proof.sx
    )
    guard poeValid2 else {
        throw TongoError.proofVerificationFailed
    }

    return true
}

// MARK: - Serialization


extension ProofOfRagequit {
    public func toSerializable() -> [String: Any] {
        return [
            "Ax": ["x": Ax.toAffine().x.description, "y": Ax.toAffine().y.description],
            "AR": ["x": AR.toAffine().x.description, "y": AR.toAffine().y.description],
            "sx": sx.description
        ]
    }
}
