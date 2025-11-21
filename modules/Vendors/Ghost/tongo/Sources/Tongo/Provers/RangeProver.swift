import Foundation
import BigInt
import SHE

// MARK: - Types

/// Proof for a single bit (0 or 1)
/// Reference: typescript-reference/tongo-sdk/src/provers/range.ts:6-12
public struct ProofOfBit: Equatable, Sendable {
    public let A0: ProjectivePoint
    public let A1: ProjectivePoint
    public let c0: BigInt
    public let s0: BigInt
    public let s1: BigInt

    public init(A0: ProjectivePoint, A1: ProjectivePoint, c0: BigInt, s0: BigInt, s1: BigInt) {
        self.A0 = A0
        self.A1 = A1
        self.c0 = c0
        self.s0 = s0
        self.s1 = s1
    }
}

/// Range proof consisting of bit commitments and proofs
/// Reference: typescript-reference/tongo-sdk/src/provers/range.ts:14-17
public struct Range: Equatable, Sendable {
    public let commitments: [ProjectivePoint]
    public let proofs: [ProofOfBit]

    public init(commitments: [ProjectivePoint], proofs: [ProofOfBit]) {
        self.commitments = commitments
        self.proofs = proofs
    }
}

/// Result of range proof generation
public struct RangeProofResult: Equatable, Sendable {
    public let r: BigInt
    public let range: Range

    public init(r: BigInt, range: Range) {
        self.r = r
        self.range = range
    }
}

// MARK: - Proof Generation

/// Generates a range proof that amount is in [0, 2^bitSize - 1]
/// Reference: typescript-reference/tongo-sdk/src/provers/range.ts:19-24
///
/// - Parameters:
///   - amount: The value to prove is in range
///   - bitSize: The number of bits (range is [0, 2^bitSize - 1])
///   - initialPrefix: Prefix for challenge computation
/// - Returns: Result containing randomness r and range proof
/// - Throws: OutOfRangeError if amount is not in the specified range
public func generateRangeProof(
    amount: BigInt,
    bitSize: Int,
    initialPrefix: BigInt
) throws -> RangeProofResult {
    // Use SHE library's range proof
    let result = try rangeProve(
        b: amount,
        bitSize: bitSize,
        g1: GENERATOR,
        g2: SECONDARY_GENERATOR,
        initialPrefix: initialPrefix
    )

    // Convert SHE BitProofWithPrefix to Tongo ProofOfBit
    let tongoProofs = result.proofs.proofs.map { bitProof -> ProofOfBit in
        ProofOfBit(
            A0: bitProof.A0,
            A1: bitProof.A1,
            c0: bitProof.c0,
            s0: bitProof.s0,
            s1: bitProof.s1
        )
    }

    let range = Range(
        commitments: result.inputs.commitments,
        proofs: tongoProofs
    )

    return RangeProofResult(r: result.r, range: range)
}

// MARK: - Verification

/// Verifies a range proof
/// Reference: typescript-reference/tongo-sdk/src/provers/range.ts:26-33
///
/// - Parameters:
///   - rangeProof: The range proof to verify
///   - bitSize: The number of bits
///   - initialPrefix: Prefix for challenge computation
/// - Returns: The accumulated commitment V if valid, nil otherwise
public func verifyRangeProof(
    rangeProof: Range,
    bitSize: Int,
    initialPrefix: BigInt
) -> ProjectivePoint? {
    // Convert Tongo ProofOfBit back to SHE BitProofWithPrefix
    let sheProofs = rangeProof.proofs.enumerated().map { (index, proof) -> BitProofWithPrefix in
        BitProofWithPrefix(
            A0: proof.A0,
            A1: proof.A1,
            prefix: initialPrefix + BigInt(index),
            c0: proof.c0,
            s0: proof.s0,
            s1: proof.s1
        )
    }

    let inputs = RangeInputs(
        g1: GENERATOR,
        g2: SECONDARY_GENERATOR,
        bitSize: bitSize,
        commitments: rangeProof.commitments
    )

    let proof = RangeProof(proofs: sheProofs)

    return rangeVerify(inputs: inputs, proof: proof)
}


extension Range {
    public func toSerializable() -> [String: Any] {
        var proofs: [[String: Any]] = []
        for bitProof in self.proofs {
            proofs.append([
                "A0": ["x": bitProof.A0.toAffine().x.description, "y": bitProof.A0.toAffine().y.description],
                "A1": ["x": bitProof.A1.toAffine().x.description, "y": bitProof.A1.toAffine().y.description],
                "c0": bitProof.c0.description,
                "s0": bitProof.s0.description,
                "s1": bitProof.s1.description
            ])
        }
        return ["proofs": proofs]
    }
}
