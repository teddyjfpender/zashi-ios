import Foundation
import BigInt
import SHE

// MARK: - Constants

/// Cairo string 'withdraw' = 8604536554778681719
/// Reference: typescript-reference/tongo-sdk/src/provers/withdraw.ts:10
public let WITHDRAW_CAIRO_STRING = BigInt("8604536554778681719")

// MARK: - Types

/// Public inputs for withdraw operation verifier
/// Reference: typescript-reference/tongo-sdk/src/provers/withdraw.ts:23-31
public struct InputsWithdraw: Equatable, Sendable {
    public let y: ProjectivePoint
    public let nonce: BigInt
    public let to: BigInt
    public let amount: BigInt
    public let currentBalance: CipherBalance
    public let bitSize: Int
    public let prefixData: GeneralPrefixData

    public init(
        y: ProjectivePoint,
        nonce: BigInt,
        to: BigInt,
        amount: BigInt,
        currentBalance: CipherBalance,
        bitSize: Int,
        prefixData: GeneralPrefixData
    ) {
        self.y = y
        self.nonce = nonce
        self.to = to
        self.amount = amount
        self.currentBalance = currentBalance
        self.bitSize = bitSize
        self.prefixData = prefixData
    }
}

/// Proof of withdraw operation
/// Reference: typescript-reference/tongo-sdk/src/provers/withdraw.ts:78-88
public struct ProofOfWithdraw: Equatable, Sendable {
    public let Ax: ProjectivePoint
    public let Ar: ProjectivePoint
    public let A: ProjectivePoint
    public let Av: ProjectivePoint
    public let sx: BigInt
    public let sb: BigInt
    public let sr: BigInt
    public let Raux: ProjectivePoint
    public let range: Range

    public init(
        Ax: ProjectivePoint,
        Ar: ProjectivePoint,
        A: ProjectivePoint,
        Av: ProjectivePoint,
        sx: BigInt,
        sb: BigInt,
        sr: BigInt,
        Raux: ProjectivePoint,
        range: Range
    ) {
        self.Ax = Ax
        self.Ar = Ar
        self.A = A
        self.Av = Av
        self.sx = sx
        self.sb = sb
        self.sr = sr
        self.Raux = Raux
        self.range = range
    }
}

/// Result of withdraw proof generation
public struct WithdrawProofResult: Equatable, Sendable {
    public let inputs: InputsWithdraw
    public let proof: ProofOfWithdraw
    public let newBalance: CipherBalance

    public init(
        inputs: InputsWithdraw,
        proof: ProofOfWithdraw,
        newBalance: CipherBalance
    ) {
        self.inputs = inputs
        self.proof = proof
        self.newBalance = newBalance
    }
}

// MARK: - Helper Functions

/// Computes prefix for withdraw operation
/// Reference: typescript-reference/tongo-sdk/src/provers/withdraw.ts:43-62
private func prefixWithdraw(
    prefixData: GeneralPrefixData,
    y: ProjectivePoint,
    nonce: BigInt,
    amount: BigInt,
    to: BigInt
) -> BigInt {
    let affine = y.toAffine()
    let sequence: [BigInt] = [
        prefixData.chainId,
        prefixData.tongoAddress,
        WITHDRAW_CAIRO_STRING,
        affine.x,
        affine.y,
        nonce,
        amount,
        to
    ]
    return computePrefix(sequence)
}

// MARK: - Proof Generation

/// Generates a withdraw operation proof
/// Reference: typescript-reference/tongo-sdk/src/provers/withdraw.ts:90-161
///
/// Proves:
/// - The caller knows the private key of the Tongo account (POE)
/// - The stored balance encrypts the claimed initial balance (POE2)
/// - The remaining balance after withdrawal is positive (Range proof + POE2)
///
/// - Parameters:
///   - privateKey: User's private key
///   - initialBalance: Current balance before withdrawal
///   - amount: Amount to withdraw
///   - to: Destination Starknet address
///   - initialCipherBalance: Current encrypted balance
///   - nonce: Account nonce
///   - bitSize: Bit size for range proof
///   - prefixData: Chain ID and Tongo address
/// - Returns: Result containing inputs, proof, and new balance
/// - Throws: TongoError.invalidStoredBalance if balance doesn't match ciphertext
///          OutOfRangeError if withdrawal would result in negative balance
public func proveWithdraw(
    privateKey: BigInt,
    initialBalance: BigInt,
    amount: BigInt,
    to: BigInt,
    initialCipherBalance: CipherBalance,
    nonce: BigInt,
    bitSize: Int,
    prefixData: GeneralPrefixData
) throws -> WithdrawProofResult {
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

    let prefix = prefixWithdraw(
        prefixData: prefixData,
        y: y,
        nonce: nonce,
        amount: amount,
        to: to
    )

    let left = initialBalance - amount

    // Generate range proof for remaining balance
    let rangeResult = try generateRangeProof(
        amount: left,
        bitSize: bitSize,
        initialPrefix: prefix
    )
    let r = rangeResult.r
    let range = rangeResult.range

    let Raux = GENERATOR.multiply(r)

    let inputs = InputsWithdraw(
        y: y,
        nonce: nonce,
        to: to,
        amount: amount,
        currentBalance: initialCipherBalance,
        bitSize: bitSize,
        prefixData: prefixData
    )

    // Generate random nonces for commitments
    let kb = generateRandom()
    let kx = generateRandom()
    let kr = generateRandom()

    // Compute commitments
    let Ax = GENERATOR.multiply(kx)
    let Ar = GENERATOR.multiply(kr)
    let A = GENERATOR.multiply(kb).add(R0.multiplyUnsafe(kx))
    let Av = GENERATOR.multiply(kb).add(SECONDARY_GENERATOR.multiply(kr))

    // Compute challenge
    let c = computeChallenge(prefix: prefix, commitments: [Ax, Ar, A, Av])

    // Compute responses
    let sb = computeS(k: kb, x: left, c: c)
    let sx = computeS(k: kx, x: x, c: c)
    let sr = computeS(k: kr, x: r, c: c)

    let proof = ProofOfWithdraw(
        Ax: Ax,
        Ar: Ar,
        A: A,
        Av: Av,
        sx: sx,
        sb: sb,
        sr: sr,
        Raux: Raux,
        range: range
    )

    // Compute new balance after withdrawal
    let cipher = createCipherBalance(
        y: y,
        amount: amount,
        random: WITHDRAW_CAIRO_STRING
    )
    let newBalance = CipherBalance(
        L: L0.subtract(cipher.L),
        R: R0.subtract(cipher.R)
    )

    return WithdrawProofResult(
        inputs: inputs,
        proof: proof,
        newBalance: newBalance
    )
}

// MARK: - Verification

/// Verifies a withdraw operation proof
/// Reference: typescript-reference/tongo-sdk/src/provers/withdraw.ts:181-214
///
/// Validates:
/// - The caller knows the private key (POE)
/// - The stored balance encrypts the correct amount after withdrawal (POE2)
/// - The remaining balance is positive (Range proof)
/// - The range proof commitment matches the balance proof (POE2)
///
/// Complexity:
/// - EC_MUL: 12 + n*5 = 172 for u32
/// - EC_ADD: 8 + n*4  = 136 for u32
///
/// - Parameters:
///   - inputs: The withdraw operation inputs
///   - proof: The proof to verify
/// - Returns: True if proof is valid
/// - Throws: TongoError.proofVerificationFailed if proof is invalid
public func verifyWithdraw(
    inputs: InputsWithdraw,
    proof: ProofOfWithdraw
) throws -> Bool {
    let bitSize = inputs.bitSize
    let prefix = prefixWithdraw(
        prefixData: inputs.prefixData,
        y: inputs.y,
        nonce: inputs.nonce,
        amount: inputs.amount,
        to: inputs.to
    )

    let c = computeChallenge(prefix: prefix, commitments: [proof.Ax, proof.Ar, proof.A, proof.Av])

    // 1. Verify POE: y = g^x
    let poeValid = poeVerifyInternal(
        y: inputs.y,
        g: GENERATOR,
        A: proof.Ax,
        c: c,
        s: proof.sx
    )
    guard poeValid else {
        throw TongoError.proofVerificationFailed
    }

    // 2. Verify POE2: (L0 - g*amount) = g^left * R0^x
    let R0 = inputs.currentBalance.R
    let L0 = inputs.currentBalance.L.subtract(GENERATOR.multiply(inputs.amount))

    let poe2Valid1 = poe2VerifyInternal(
        y: L0,
        g1: GENERATOR,
        g2: R0,
        A: proof.A,
        c: c,
        s1: proof.sb,
        s2: proof.sx
    )
    guard poe2Valid1 else {
        throw TongoError.proofVerificationFailed
    }

    // 3. Verify range proof for remaining balance
    guard let V = verifyRangeProof(
        rangeProof: proof.range,
        bitSize: bitSize,
        initialPrefix: prefix
    ) else {
        throw TongoError.proofVerificationFailed
    }

    // 4. Verify POE2: V = g^left * h^r
    let poe2Valid2 = poe2VerifyInternal(
        y: V,
        g1: GENERATOR,
        g2: SECONDARY_GENERATOR,
        A: proof.Av,
        c: c,
        s1: proof.sb,
        s2: proof.sr
    )
    guard poe2Valid2 else {
        throw TongoError.proofVerificationFailed
    }

    return true
}

// MARK: - Serialization


extension ProofOfWithdraw {
    public func toSerializable() -> [String: Any] {
        return [
            "Ax": ["x": Ax.toAffine().x.description, "y": Ax.toAffine().y.description],
            "Ar": ["x": Ar.toAffine().x.description, "y": Ar.toAffine().y.description],
            "A": ["x": A.toAffine().x.description, "y": A.toAffine().y.description],
            "Av": ["x": Av.toAffine().x.description, "y": Av.toAffine().y.description],
            "sx": sx.description,
            "sb": sb.description,
            "sr": sr.description,
            "Raux": ["x": Raux.toAffine().x.description, "y": Raux.toAffine().y.description],
            "range": range.toSerializable()
        ]
    }
}
