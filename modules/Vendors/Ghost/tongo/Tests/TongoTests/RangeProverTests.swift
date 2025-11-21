import Testing
import BigInt
@testable import Tongo
@testable import SHE

/**
 * Range Prover Tests
 * Validates bit decomposition range proofs
 * Reference: typescript-reference/tongo-sdk/src/provers/range.ts
 */

struct RangeProverTests {

    /// Test Range structure
    @Test func rangeStructureCreation() {
        let commitments = [
            GENERATOR.multiply(BigInt(1)),
            GENERATOR.multiply(BigInt(2)),
            GENERATOR.multiply(BigInt(3))
        ]
        let proofs = [
            ProofOfBit(
                A0: GENERATOR,
                A1: GENERATOR.multiply(BigInt(2)),
                c0: BigInt(10),
                s0: BigInt(20),
                s1: BigInt(30)
            ),
            ProofOfBit(
                A0: GENERATOR.multiply(BigInt(3)),
                A1: GENERATOR.multiply(BigInt(4)),
                c0: BigInt(11),
                s0: BigInt(21),
                s1: BigInt(31)
            ),
            ProofOfBit(
                A0: GENERATOR.multiply(BigInt(5)),
                A1: GENERATOR.multiply(BigInt(6)),
                c0: BigInt(12),
                s0: BigInt(22),
                s1: BigInt(32)
            )
        ]

        let range = Range(commitments: commitments, proofs: proofs)

        #expect(range.commitments.count == 3)
        #expect(range.proofs.count == 3)
        #expect(range.commitments == commitments)
        #expect(range.proofs == proofs)
    }

    /// Test ProofOfBit structure
    @Test func proofOfBitStructure() {
        let proof = ProofOfBit(
            A0: GENERATOR,
            A1: GENERATOR.multiply(BigInt(2)),
            c0: BigInt(100),
            s0: BigInt(200),
            s1: BigInt(300)
        )

        #expect(proof.A0 == GENERATOR)
        #expect(proof.A1 == GENERATOR.multiply(BigInt(2)))
        #expect(proof.c0 == BigInt(100))
        #expect(proof.s0 == BigInt(200))
        #expect(proof.s1 == BigInt(300))
    }

    /// Test simple range proof generation (4-bit)
    @Test func simpleRangeProofGeneration() throws {
        let amount = BigInt(10)  // Within 4-bit range [0, 15]
        let bitSize = 4
        let initialPrefix = BigInt(1000)

        let result = try generateRangeProof(
            amount: amount,
            bitSize: bitSize,
            initialPrefix: initialPrefix
        )

        // Verify structure
        #expect(result.range.commitments.count == bitSize)
        #expect(result.range.proofs.count == bitSize)
        #expect(result.r > 0)  // Random value used

        // Verify range proof
        let verified = verifyRangeProof(
            rangeProof: result.range,
            bitSize: bitSize,
            initialPrefix: initialPrefix
        )

        #expect(verified != nil)
    }

    /// Test 8-bit range proof
    @Test func eightBitRangeProof() throws {
        let amount = BigInt(42)  // Test value from TypeScript
        let bitSize = 8
        let initialPrefix = BigInt(123456)

        let result = try generateRangeProof(
            amount: amount,
            bitSize: bitSize,
            initialPrefix: initialPrefix
        )

        #expect(result.range.commitments.count == 8)
        #expect(result.range.proofs.count == 8)

        // Binary decomposition of 42: [0,1,0,1,0,1,0,0] (little-endian)
        // We can't directly verify bits, but the range proof should verify

        let verified = verifyRangeProof(
            rangeProof: result.range,
            bitSize: bitSize,
            initialPrefix: initialPrefix
        )

        #expect(verified != nil)
    }

    /// Test 32-bit range proof
    @Test func thirtyTwoBitRangeProof() throws {
        let amount = BigInt(1234567)
        let bitSize = 32
        let initialPrefix = BigInt(999)

        let result = try generateRangeProof(
            amount: amount,
            bitSize: bitSize,
            initialPrefix: initialPrefix
        )

        #expect(result.range.commitments.count == 32)
        #expect(result.range.proofs.count == 32)

        let verified = verifyRangeProof(
            rangeProof: result.range,
            bitSize: bitSize,
            initialPrefix: initialPrefix
        )

        #expect(verified != nil)
    }

    /// Test range proof for zero
    @Test func rangeProofForZero() throws {
        let amount = BigInt(0)
        let bitSize = 8
        let initialPrefix = BigInt(5000)

        let result = try generateRangeProof(
            amount: amount,
            bitSize: bitSize,
            initialPrefix: initialPrefix
        )

        #expect(result.range.commitments.count == 8)
        #expect(result.range.proofs.count == 8)

        let verified = verifyRangeProof(
            rangeProof: result.range,
            bitSize: bitSize,
            initialPrefix: initialPrefix
        )

        #expect(verified != nil)
    }

    /// Test range proof for maximum value
    @Test func rangeProofForMaxValue() throws {
        let bitSize = 8
        let maxValue = (BigInt(1) << bitSize) - 1  // 255 for 8-bit
        let initialPrefix = BigInt(7000)

        let result = try generateRangeProof(
            amount: maxValue,
            bitSize: bitSize,
            initialPrefix: initialPrefix
        )

        let verified = verifyRangeProof(
            rangeProof: result.range,
            bitSize: bitSize,
            initialPrefix: initialPrefix
        )

        #expect(verified != nil)
    }

    /// Test out-of-range detection
    @Test func outOfRangeDetection() {
        let bitSize = 8
        let outOfRangeValue = BigInt(256)  // Too large for 8-bit
        let initialPrefix = BigInt(8000)

        #expect(throws: OutOfRangeError.self) {
            _ = try generateRangeProof(
                amount: outOfRangeValue,
                bitSize: bitSize,
                initialPrefix: initialPrefix
            )
        }
    }

    /// Test negative value detection
    @Test func negativeValueDetection() {
        let bitSize = 8
        let negativeValue = BigInt(-1)
        let initialPrefix = BigInt(9000)

        #expect(throws: OutOfRangeError.self) {
            _ = try generateRangeProof(
                amount: negativeValue,
                bitSize: bitSize,
                initialPrefix: initialPrefix
            )
        }
    }

    /// Test different amounts produce different proofs
    @Test func differentAmountsProduceDifferentProofs() throws {
        let bitSize = 8
        let initialPrefix = BigInt(10000)

        let result1 = try generateRangeProof(
            amount: BigInt(10),
            bitSize: bitSize,
            initialPrefix: initialPrefix
        )

        let result2 = try generateRangeProof(
            amount: BigInt(20),
            bitSize: bitSize,
            initialPrefix: initialPrefix
        )

        // Different amounts should produce different commitments
        #expect(result1.range.commitments != result2.range.commitments)
    }

    /// Test range proof determinism with same random
    /// Note: In practice, range proofs use random nonces so proofs differ
    @Test func rangeProofNonDeterminism() throws {
        let amount = BigInt(50)
        let bitSize = 8
        let initialPrefix = BigInt(11000)

        let result1 = try generateRangeProof(
            amount: amount,
            bitSize: bitSize,
            initialPrefix: initialPrefix
        )

        let result2 = try generateRangeProof(
            amount: amount,
            bitSize: bitSize,
            initialPrefix: initialPrefix
        )

        // Due to random nonces, commitments should differ
        // But both should verify
        let verified1 = verifyRangeProof(
            rangeProof: result1.range,
            bitSize: bitSize,
            initialPrefix: initialPrefix
        )
        let verified2 = verifyRangeProof(
            rangeProof: result2.range,
            bitSize: bitSize,
            initialPrefix: initialPrefix
        )

        #expect(verified1 != nil)
        #expect(verified2 != nil)
        #expect(result1.range.commitments != result2.range.commitments)
    }
}
