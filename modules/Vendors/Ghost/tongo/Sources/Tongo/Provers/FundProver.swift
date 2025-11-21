import Foundation
import BigInt
import SHE

// MARK: - Constants

/// Cairo string 'fund' = 1718972004
/// Reference: typescript-reference/tongo-sdk/src/provers/fund.ts:11
public let FUND_CAIRO_STRING = BigInt(1718972004)

// MARK: - Types

/// Public inputs for fund operation verifier
/// Reference: typescript-reference/tongo-sdk/src/provers/fund.ts:14-26
public struct InputsFund: Equatable, Sendable {
    public let y: ProjectivePoint
    public let amount: BigInt
    public let nonce: BigInt
    public let prefixData: GeneralPrefixData

    public init(y: ProjectivePoint, amount: BigInt, nonce: BigInt, prefixData: GeneralPrefixData) {
        self.y = y
        self.amount = amount
        self.nonce = nonce
        self.prefixData = prefixData
    }
}

/// Proof of fund operation (POE-based)
/// Reference: typescript-reference/tongo-sdk/src/provers/fund.ts:48-56
public struct ProofOfFund: Equatable, Sendable {
    public let Ax: ProjectivePoint
    public let sx: BigInt

    public init(Ax: ProjectivePoint, sx: BigInt) {
        self.Ax = Ax
        self.sx = sx
    }
}

/// Result of fund proof generation
public struct FundProofResult: Equatable, Sendable {
    public let inputs: InputsFund
    public let proof: ProofOfFund
    public let newBalance: CipherBalance

    public init(inputs: InputsFund, proof: ProofOfFund, newBalance: CipherBalance) {
        self.inputs = inputs
        self.proof = proof
        self.newBalance = newBalance
    }
}

// MARK: - Prefix Computation

/// Computes the prefix by hashing public inputs
/// Reference: typescript-reference/tongo-sdk/src/provers/fund.ts:33-45
///
/// - Parameters:
///   - y: The Tongo account to fund
///   - amount: The amount to fund
///   - nonce: The account nonce
///   - prefixData: General prefix data
/// - Returns: Poseidon hash of the inputs
public func prefixFund(
    y: ProjectivePoint,
    amount: BigInt,
    nonce: BigInt,
    prefixData: GeneralPrefixData
) -> BigInt {
    let affine = y.toAffine()
    let seq: [BigInt] = [
        prefixData.chainId,
        prefixData.tongoAddress,
        FUND_CAIRO_STRING,
        affine.x,
        affine.y,
        amount,
        nonce
    ]
    return computePrefix(seq)
}

// MARK: - Proof Generation

/// Generates a fund operation proof
/// Reference: typescript-reference/tongo-sdk/src/provers/fund.ts:58-89
///
/// - Parameters:
///   - privateKey: User's private key
///   - amountToFund: Amount to add to the account
///   - initialBalance: Current balance (for verification)
///   - initialCipherBalance: Current encrypted balance
///   - nonce: Account nonce
///   - prefixData: General prefix data
/// - Returns: Proof result with inputs, proof, and new balance
/// - Throws: TongoError.invalidStoredBalance if balance doesn't match ciphertext
public func proveFund(
    privateKey: BigInt,
    amountToFund: BigInt,
    initialBalance: BigInt,
    initialCipherBalance: CipherBalance,
    nonce: BigInt,
    prefixData: GeneralPrefixData
) throws -> FundProofResult {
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

    // Create inputs
    let inputs = InputsFund(
        y: y,
        amount: amountToFund,
        nonce: nonce,
        prefixData: prefixData
    )

    // Compute prefix for Fiat-Shamir
    let prefix = prefixFund(
        y: y,
        amount: amountToFund,
        nonce: nonce,
        prefixData: prefixData
    )

    // Generate POE proof: Prove knowledge of x such that y = g^x
    let (_, poeResult) = poeProve(x: x, g: GENERATOR, prefix: prefix)

    let proof = ProofOfFund(
        Ax: poeResult.A,
        sx: poeResult.s
    )

    // Compute new balance after funding
    // We use FUND_CAIRO_STRING as deterministic "random" for the funding cipher
    let cipher = createCipherBalance(
        y: y,
        amount: amountToFund,
        random: FUND_CAIRO_STRING
    )
    let newBalance = CipherBalance(
        L: L0.add(cipher.L),
        R: R0.add(cipher.R)
    )

    return FundProofResult(inputs: inputs, proof: proof, newBalance: newBalance)
}

// MARK: - Verification

/// Verifies a fund operation proof
/// Reference: typescript-reference/tongo-sdk/src/provers/fund.ts:92-112
///
/// Proves knowledge of private key using POE verification.
///
/// Complexity:
/// - EC_MUL: 2
/// - EC_ADD: 1
///
/// - Parameters:
///   - inputs: The fund operation inputs
///   - proof: The proof to verify
/// - Throws: TongoError.proofVerificationFailed if proof is invalid
public func verifyFund(
    inputs: InputsFund,
    proof: ProofOfFund
) throws -> Bool {
    // Compute prefix
    let prefix = prefixFund(
        y: inputs.y,
        amount: inputs.amount,
        nonce: inputs.nonce,
        prefixData: inputs.prefixData
    )

    // Create POE inputs and proof
    let poeInputs = PoeInputs(y: inputs.y, g: GENERATOR)
    let poeProof = PoeProofWithPrefix(A: proof.Ax, prefix: prefix, s: proof.sx)

    // Verify POE: y = g^x
    let valid = poeVerifyWithPrefix(inputs: poeInputs, proof: poeProof)

    guard valid else {
        throw TongoError.proofVerificationFailed
    }

    return true
}

// MARK: - Serialization

extension ProofOfFund {
    /// Serialize ProofOfFund to dictionary for calldata
    public func toSerializable() -> [String: Any] {
        let affineAx = Ax.toAffine()
        return [
            "Ax": ["x": affineAx.x.description, "y": affineAx.y.description],
            "sx": sx.description
        ]
    }
}
