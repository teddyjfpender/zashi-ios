import Foundation
import BigInt
import SHE

// MARK: - Constants

/// Cairo string 'rollover' = 8245928655720965490
/// Reference: typescript-reference/tongo-sdk/src/provers/rollover.ts:9
public let ROLLOVER_CAIRO_STRING = BigInt("8245928655720965490")

// MARK: - Types

/// Public inputs for rollover operation verifier
/// Reference: typescript-reference/tongo-sdk/src/provers/rollover.ts:18-22
public struct InputsRollover: Equatable, Sendable {
    public let y: ProjectivePoint
    public let nonce: BigInt
    public let prefixData: GeneralPrefixData

    public init(
        y: ProjectivePoint,
        nonce: BigInt,
        prefixData: GeneralPrefixData
    ) {
        self.y = y
        self.nonce = nonce
        self.prefixData = prefixData
    }
}

/// Proof of rollover operation
/// Reference: typescript-reference/tongo-sdk/src/provers/rollover.ts:30-33
public struct ProofOfRollover: Equatable, Sendable {
    public let Ax: ProjectivePoint
    public let sx: BigInt

    public init(Ax: ProjectivePoint, sx: BigInt) {
        self.Ax = Ax
        self.sx = sx
    }
}

/// Result of rollover proof generation
public struct RolloverProofResult: Equatable, Sendable {
    public let inputs: InputsRollover
    public let proof: ProofOfRollover

    public init(inputs: InputsRollover, proof: ProofOfRollover) {
        self.inputs = inputs
        self.proof = proof
    }
}

// MARK: - Helper Functions

/// Computes prefix for rollover operation
/// Reference: typescript-reference/tongo-sdk/src/provers/rollover.ts:35-46
private func prefixRollover(_ inputs: InputsRollover) -> BigInt {
    let affine = inputs.y.toAffine()
    let sequence: [BigInt] = [
        inputs.prefixData.chainId,
        inputs.prefixData.tongoAddress,
        ROLLOVER_CAIRO_STRING,
        affine.x,
        affine.y,
        inputs.nonce
    ]
    return computePrefix(sequence)
}

// MARK: - Proof Generation

/// Generates a rollover operation proof
/// Reference: typescript-reference/tongo-sdk/src/provers/rollover.ts:48-59
///
/// Proves:
/// - The caller knows the private key of the Tongo account (POE)
///
/// - Parameters:
///   - privateKey: User's private key
///   - nonce: Account nonce
///   - prefixData: Chain ID and Tongo address
/// - Returns: Result containing inputs and proof
public func proveRollover(
    privateKey: BigInt,
    nonce: BigInt,
    prefixData: GeneralPrefixData
) throws -> RolloverProofResult {
    let x = privateKey
    let y = GENERATOR.multiply(x)

    let inputs = InputsRollover(
        y: y,
        nonce: nonce,
        prefixData: prefixData
    )

    let prefix = prefixRollover(inputs)

    // Use POE protocol to prove knowledge of private key
    let (_, poeResult) = poeProve(x: x, g: GENERATOR, prefix: prefix)

    let proof = ProofOfRollover(
        Ax: poeResult.A,
        sx: poeResult.s
    )

    return RolloverProofResult(inputs: inputs, proof: proof)
}

// MARK: - Verification

/// Verifies a rollover operation proof
/// Reference: typescript-reference/tongo-sdk/src/provers/rollover.ts:74-81
///
/// Validates:
/// - The caller knows the private key of the Tongo account (POE)
///
/// Complexity:
/// - EC_MUL: 2
/// - EC_ADD: 1
///
/// - Parameters:
///   - inputs: The rollover operation inputs
///   - proof: The proof to verify
/// - Returns: True if proof is valid
/// - Throws: TongoError.proofVerificationFailed if proof is invalid
public func verifyRollover(
    inputs: InputsRollover,
    proof: ProofOfRollover
) throws -> Bool {
    let prefix = prefixRollover(inputs)
    let c = computeChallenge(prefix: prefix, commitments: [proof.Ax])

    let valid = poeVerifyInternal(
        y: inputs.y,
        g: GENERATOR,
        A: proof.Ax,
        c: c,
        s: proof.sx
    )

    guard valid else {
        throw TongoError.proofVerificationFailed
    }

    return true
}

// MARK: - Serialization


extension ProofOfRollover {
    public func toSerializable() -> [String: Any] {
        return [
            "Ax": ["x": Ax.toAffine().x.description, "y": Ax.toAffine().y.description],
            "sx": sx.description
        ]
    }
}
