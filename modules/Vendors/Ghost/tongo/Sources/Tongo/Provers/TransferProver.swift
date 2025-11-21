import Foundation
import BigInt
import SHE

// MARK: - Constants

/// Cairo string 'transfer' = 8390876182755042674
/// Reference: typescript-reference/tongo-sdk/src/provers/transfer.ts:10
public let TRANSFER_CAIRO_STRING = BigInt("8390876182755042674")

// MARK: - Types

/// Public inputs for transfer operation verifier
/// Reference: typescript-reference/tongo-sdk/src/provers/transfer.ts:24-33
public struct InputsTransfer: Equatable, Sendable {
    public let from: ProjectivePoint
    public let to: ProjectivePoint
    public let nonce: BigInt
    public let currentBalance: CipherBalance
    public let transferBalance: CipherBalance
    public let transferBalanceSelf: CipherBalance
    public let bitSize: Int
    public let prefixData: GeneralPrefixData

    public init(
        from: ProjectivePoint,
        to: ProjectivePoint,
        nonce: BigInt,
        currentBalance: CipherBalance,
        transferBalance: CipherBalance,
        transferBalanceSelf: CipherBalance,
        bitSize: Int,
        prefixData: GeneralPrefixData
    ) {
        self.from = from
        self.to = to
        self.nonce = nonce
        self.currentBalance = currentBalance
        self.transferBalance = transferBalance
        self.transferBalanceSelf = transferBalanceSelf
        self.bitSize = bitSize
        self.prefixData = prefixData
    }
}

/// Proof of transfer operation
/// Reference: typescript-reference/tongo-sdk/src/provers/transfer.ts:66-84
public struct ProofOfTransfer: Equatable, Sendable {
    public let Ax: ProjectivePoint
    public let Ar: ProjectivePoint
    public let Ar2: ProjectivePoint
    public let Ab: ProjectivePoint
    public let Ab2: ProjectivePoint
    public let Av: ProjectivePoint
    public let Av2: ProjectivePoint
    public let Abar: ProjectivePoint
    public let sx: BigInt
    public let sr: BigInt
    public let sb: BigInt
    public let sb2: BigInt
    public let sr2: BigInt
    public let Raux: ProjectivePoint
    public let range: Range
    public let Raux2: ProjectivePoint
    public let range2: Range

    public init(
        Ax: ProjectivePoint,
        Ar: ProjectivePoint,
        Ar2: ProjectivePoint,
        Ab: ProjectivePoint,
        Ab2: ProjectivePoint,
        Av: ProjectivePoint,
        Av2: ProjectivePoint,
        Abar: ProjectivePoint,
        sx: BigInt,
        sr: BigInt,
        sb: BigInt,
        sb2: BigInt,
        sr2: BigInt,
        Raux: ProjectivePoint,
        range: Range,
        Raux2: ProjectivePoint,
        range2: Range
    ) {
        self.Ax = Ax
        self.Ar = Ar
        self.Ar2 = Ar2
        self.Ab = Ab
        self.Ab2 = Ab2
        self.Av = Av
        self.Av2 = Av2
        self.Abar = Abar
        self.sx = sx
        self.sr = sr
        self.sb = sb
        self.sb2 = sb2
        self.sr2 = sr2
        self.Raux = Raux
        self.range = range
        self.Raux2 = Raux2
        self.range2 = range2
    }
}

/// Result of transfer proof generation
public struct TransferProofResult: Equatable, Sendable {
    public let inputs: InputsTransfer
    public let proof: ProofOfTransfer
    public let newBalance: CipherBalance

    public init(inputs: InputsTransfer, proof: ProofOfTransfer, newBalance: CipherBalance) {
        self.inputs = inputs
        self.proof = proof
        self.newBalance = newBalance
    }
}

// MARK: - Helper Functions

/// Computes prefix for transfer operation
/// Reference: typescript-reference/tongo-sdk/src/provers/transfer.ts:46-64
private func prefixTransfer(
    prefixData: GeneralPrefixData,
    from: ProjectivePoint,
    to: ProjectivePoint,
    nonce: BigInt
) -> BigInt {
    let fromAffine = from.toAffine()
    let toAffine = to.toAffine()
    let sequence: [BigInt] = [
        prefixData.chainId,
        prefixData.tongoAddress,
        TRANSFER_CAIRO_STRING,
        fromAffine.x,
        fromAffine.y,
        toAffine.x,
        toAffine.y,
        nonce
    ]
    return computePrefix(sequence)
}

// MARK: - Proof Generation

/// Generates a transfer operation proof
/// Reference: typescript-reference/tongo-sdk/src/provers/transfer.ts:86-186
public func proveTransfer(
    privateKey: BigInt,
    to: ProjectivePoint,
    initialBalance: BigInt,
    amountToTransfer: BigInt,
    initialCipherBalance: CipherBalance,
    nonce: BigInt,
    bitSize: Int,
    prefixData: GeneralPrefixData
) throws -> TransferProofResult {
    let x = privateKey
    let y = GENERATOR.multiply(x)
    let L0 = initialCipherBalance.L
    let R0 = initialCipherBalance.R
    let b = amountToTransfer
    let b0 = initialBalance

    let prefix = prefixTransfer(prefixData: prefixData, from: y, to: to, nonce: nonce)

    // Generate range proof for transfer amount
    let rangeResult1 = try generateRangeProof(amount: b, bitSize: bitSize, initialPrefix: prefix)
    let r = rangeResult1.r
    let range = rangeResult1.range

    let transferBalanceSelf = createCipherBalance(y: y, amount: b, random: r)
    let transferBalance = createCipherBalance(y: to, amount: b, random: r)
    let Raux = GENERATOR.multiply(r)

    // Generate range proof for remaining balance
    let bLeft = b0 - b
    let rangeResult2 = try generateRangeProof(amount: bLeft, bitSize: bitSize, initialPrefix: prefix)
    let r2 = rangeResult2.r
    let range2 = rangeResult2.range
    let Raux2 = GENERATOR.multiply(r2)

    let inputs = InputsTransfer(
        from: y,
        to: to,
        nonce: nonce,
        currentBalance: initialCipherBalance,
        transferBalance: transferBalance,
        transferBalanceSelf: transferBalanceSelf,
        bitSize: bitSize,
        prefixData: prefixData
    )

    let G = R0.subtract(transferBalanceSelf.R)

    // Generate random nonces
    let kx = generateRandom()
    let kb = generateRandom()
    let kr = generateRandom()
    let kb2 = generateRandom()
    let kr2 = generateRandom()

    // Compute commitments
    let Ax = GENERATOR.multiply(kx)
    let Ar = GENERATOR.multiply(kr)
    let Ar2 = GENERATOR.multiply(kr2)
    let Ab = GENERATOR.multiply(kb).add(y.multiplyUnsafe(kr))
    let Abar = GENERATOR.multiply(kb).add(to.multiplyUnsafe(kr))
    let Av = GENERATOR.multiply(kb).add(SECONDARY_GENERATOR.multiply(kr))
    let Ab2 = GENERATOR.multiply(kb2).add(G.multiplyUnsafe(kx))
    let Av2 = GENERATOR.multiply(kb2).add(SECONDARY_GENERATOR.multiply(kr2))

    let commitments = [Ax, Ar, Ar2, Ab, Ab2, Av, Av2, Abar]
    let c = computeChallenge(prefix: prefix, commitments: commitments)

    // Compute responses
    let sx = computeS(k: kx, x: x, c: c)
    let sb = computeS(k: kb, x: b, c: c)
    let sr = computeS(k: kr, x: r, c: c)
    let sb2 = computeS(k: kb2, x: bLeft, c: c)
    let sr2 = computeS(k: kr2, x: r2, c: c)

    let proof = ProofOfTransfer(
        Ax: Ax, Ar: Ar, Ar2: Ar2, Ab: Ab, Ab2: Ab2, Av: Av, Av2: Av2, Abar: Abar,
        sx: sx, sr: sr, sb: sb, sb2: sb2, sr2: sr2,
        Raux: Raux, range: range, Raux2: Raux2, range2: range2
    )

    let newBalance = CipherBalance(
        L: L0.subtract(transferBalanceSelf.L),
        R: R0.subtract(transferBalanceSelf.R)
    )

    return TransferProofResult(inputs: inputs, proof: proof, newBalance: newBalance)
}

// MARK: - Verification

/// Verifies a transfer operation proof
/// Reference: typescript-reference/tongo-sdk/src/provers/transfer.ts:210-275
public func verifyTransfer(
    inputs: InputsTransfer,
    proof: ProofOfTransfer
) throws -> Bool {
    let bitSize = inputs.bitSize
    let prefix = prefixTransfer(
        prefixData: inputs.prefixData,
        from: inputs.from,
        to: inputs.to,
        nonce: inputs.nonce
    )

    let c = computeChallenge(prefix: prefix, commitments: [
        proof.Ax, proof.Ar, proof.Ar2, proof.Ab, proof.Ab2, proof.Av, proof.Av2, proof.Abar
    ])

    let CL = inputs.currentBalance.L
    let CR = inputs.currentBalance.R
    let L = inputs.transferBalanceSelf.L
    let R = inputs.transferBalanceSelf.R
    let Lbar = inputs.transferBalance.L

    // 1. Verify POE: y = g^x
    guard poeVerifyInternal(y: inputs.from, g: GENERATOR, A: proof.Ax, c: c, s: proof.sx) else {
        throw TongoError.proofVerificationFailed
    }

    // 2. Verify POE: R = g^r
    guard poeVerifyInternal(y: R, g: GENERATOR, A: proof.Ar, c: c, s: proof.sr) else {
        throw TongoError.proofVerificationFailed
    }

    // 3. Verify POE2: L = g^b * y^r
    guard poe2VerifyInternal(y: L, g1: GENERATOR, g2: inputs.from, A: proof.Ab, c: c, s1: proof.sb, s2: proof.sr) else {
        throw TongoError.proofVerificationFailed
    }

    // 4. Verify POE2: L_bar = g^b * to^r
    guard poe2VerifyInternal(y: Lbar, g1: GENERATOR, g2: inputs.to, A: proof.Abar, c: c, s1: proof.sb, s2: proof.sr) else {
        throw TongoError.proofVerificationFailed
    }

    // 5. Verify range proof for transfer amount
    guard let V = verifyRangeProof(rangeProof: proof.range, bitSize: bitSize, initialPrefix: prefix) else {
        throw TongoError.proofVerificationFailed
    }

    // 6. Verify POE2: V = g^b * h^r
    guard poe2VerifyInternal(y: V, g1: GENERATOR, g2: SECONDARY_GENERATOR, A: proof.Av, c: c, s1: proof.sb, s2: proof.sr) else {
        throw TongoError.proofVerificationFailed
    }

    // 7. Verify POE2: Y = g^b_left * G^x where Y = CL - L, G = CR - R
    let Y = CL.subtract(L)
    let G = CR.subtract(R)
    guard poe2VerifyInternal(y: Y, g1: GENERATOR, g2: G, A: proof.Ab2, c: c, s1: proof.sb2, s2: proof.sx) else {
        throw TongoError.proofVerificationFailed
    }

    // 8. Verify range proof for remaining balance
    guard let V2 = verifyRangeProof(rangeProof: proof.range2, bitSize: bitSize, initialPrefix: prefix) else {
        throw TongoError.proofVerificationFailed
    }

    // 9. Verify POE2: V2 = g^b_left * h^r2
    guard poe2VerifyInternal(y: V2, g1: GENERATOR, g2: SECONDARY_GENERATOR, A: proof.Av2, c: c, s1: proof.sb2, s2: proof.sr2) else {
        throw TongoError.proofVerificationFailed
    }

    return true
}

// MARK: - Serialization



extension ProofOfTransfer {
    public func toSerializable() -> [String: Any] {
        return [
            "Ax": ["x": Ax.toAffine().x.description, "y": Ax.toAffine().y.description],
            "Ar": ["x": Ar.toAffine().x.description, "y": Ar.toAffine().y.description],
            "Ar2": ["x": Ar2.toAffine().x.description, "y": Ar2.toAffine().y.description],
            "Ab": ["x": Ab.toAffine().x.description, "y": Ab.toAffine().y.description],
            "Ab2": ["x": Ab2.toAffine().x.description, "y": Ab2.toAffine().y.description],
            "Av": ["x": Av.toAffine().x.description, "y": Av.toAffine().y.description],
            "Av2": ["x": Av2.toAffine().x.description, "y": Av2.toAffine().y.description],
            "Abar": ["x": Abar.toAffine().x.description, "y": Abar.toAffine().y.description],
            "sx": sx.description,
            "sr": sr.description,
            "sb": sb.description,
            "sb2": sb2.description,
            "sr2": sr2.description,
            "Raux": ["x": Raux.toAffine().x.description, "y": Raux.toAffine().y.description],
            "range": range.toSerializable(),
            "Raux2": ["x": Raux2.toAffine().x.description, "y": Raux2.toAffine().y.description],
            "range2": range2.toSerializable()
        ]
    }
}
