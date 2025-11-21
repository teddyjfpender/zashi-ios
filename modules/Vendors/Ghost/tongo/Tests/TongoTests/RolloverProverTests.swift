import Testing
import BigInt
@testable import Tongo
@testable import SHE

/**
 * Rollover Prover Tests
 * Validates rollover operation proofs (POE-based)
 * Reference: typescript-reference/tongo-sdk/src/provers/rollover.ts
 */

struct RolloverProverTests {

    /// Test constants
    static let TEST_PRIVATE_KEY = BigInt(290820943832)
    static let TEST_CHAIN_ID = BigInt(23448594291968334)  // Cairo string for SN_MAIN
    static let TEST_TONGO_ADDRESS = BigInt("123456789abcdef", radix: 16)!
    static let TEST_NONCE = BigInt(42)

    /// Test InputsRollover structure
    @Test func rolloverInputsCreation() {
        let publicKey = GENERATOR.multiply(Self.TEST_PRIVATE_KEY)
        let prefixData = GeneralPrefixData(
            chainId: Self.TEST_CHAIN_ID,
            tongoAddress: Self.TEST_TONGO_ADDRESS
        )

        let inputs = InputsRollover(
            y: publicKey,
            nonce: Self.TEST_NONCE,
            prefixData: prefixData
        )

        #expect(inputs.y == publicKey)
        #expect(inputs.nonce == Self.TEST_NONCE)
        #expect(inputs.prefixData.chainId == Self.TEST_CHAIN_ID)
        #expect(inputs.prefixData.tongoAddress == Self.TEST_TONGO_ADDRESS)
    }

    /// Test ProofOfRollover structure
    @Test func proofOfRolloverStructure() {
        let proof = ProofOfRollover(
            Ax: GENERATOR,
            sx: BigInt(123)
        )

        #expect(proof.Ax == GENERATOR)
        #expect(proof.sx == BigInt(123))
    }

    /// Test complete rollover proof flow
    @Test func completeRolloverProofFlow() throws {
        let prefixData = GeneralPrefixData(
            chainId: Self.TEST_CHAIN_ID,
            tongoAddress: Self.TEST_TONGO_ADDRESS
        )

        let result = try proveRollover(
            privateKey: Self.TEST_PRIVATE_KEY,
            nonce: Self.TEST_NONCE,
            prefixData: prefixData
        )

        // Verify structure
        let expectedPublicKey = GENERATOR.multiply(Self.TEST_PRIVATE_KEY)
        #expect(result.inputs.y == expectedPublicKey)
        #expect(result.inputs.nonce == Self.TEST_NONCE)
        #expect(result.proof.sx > 0)

        // Verify proof
        let valid = try verifyRollover(inputs: result.inputs, proof: result.proof)
        #expect(valid == true)
    }

    /// Test prefix computation
    @Test func prefixRolloverComputation() throws {
        let publicKey = GENERATOR.multiply(Self.TEST_PRIVATE_KEY)
        let prefixData = GeneralPrefixData(
            chainId: Self.TEST_CHAIN_ID,
            tongoAddress: Self.TEST_TONGO_ADDRESS
        )

        // Compute expected prefix manually
        let affine = publicKey.toAffine()
        let expectedPrefix = computePrefix([
            Self.TEST_CHAIN_ID,
            Self.TEST_TONGO_ADDRESS,
            ROLLOVER_CAIRO_STRING,
            affine.x,
            affine.y,
            Self.TEST_NONCE
        ])

        // Generate proof and verify it uses correct prefix
        let result = try proveRollover(
            privateKey: Self.TEST_PRIVATE_KEY,
            nonce: Self.TEST_NONCE,
            prefixData: prefixData
        )

        // If prefix is correct, verification should succeed
        let valid = try verifyRollover(inputs: result.inputs, proof: result.proof)
        #expect(valid == true)
        #expect(expectedPrefix > 0)
    }

    /// Test different keys produce different proofs
    @Test func rolloverProofDifferentKeys() throws {
        let prefixData = GeneralPrefixData(
            chainId: Self.TEST_CHAIN_ID,
            tongoAddress: Self.TEST_TONGO_ADDRESS
        )

        let result1 = try proveRollover(
            privateKey: BigInt(12345),
            nonce: Self.TEST_NONCE,
            prefixData: prefixData
        )

        let result2 = try proveRollover(
            privateKey: BigInt(67890),
            nonce: Self.TEST_NONCE,
            prefixData: prefixData
        )

        // Different keys should produce different public keys
        #expect(result1.inputs.y != result2.inputs.y)

        // Each proof should verify for its own inputs
        #expect(try verifyRollover(inputs: result1.inputs, proof: result1.proof))
        #expect(try verifyRollover(inputs: result2.inputs, proof: result2.proof))
    }

    /// Test different nonces produce different proofs
    @Test func rolloverProofDifferentNonces() throws {
        let prefixData = GeneralPrefixData(
            chainId: Self.TEST_CHAIN_ID,
            tongoAddress: Self.TEST_TONGO_ADDRESS
        )

        let result1 = try proveRollover(
            privateKey: Self.TEST_PRIVATE_KEY,
            nonce: BigInt(10),
            prefixData: prefixData
        )

        let result2 = try proveRollover(
            privateKey: Self.TEST_PRIVATE_KEY,
            nonce: BigInt(20),
            prefixData: prefixData
        )

        // Same key but different nonces
        #expect(result1.inputs.y == result2.inputs.y)
        #expect(result1.inputs.nonce != result2.inputs.nonce)

        // Different nonces should produce different proofs (due to different prefix/challenge)
        #expect(result1.proof.sx != result2.proof.sx)

        // Each proof should verify for its own inputs
        #expect(try verifyRollover(inputs: result1.inputs, proof: result1.proof))
        #expect(try verifyRollover(inputs: result2.inputs, proof: result2.proof))
    }

    /// Test different chain IDs produce different proofs
    @Test func rolloverProofDifferentChainIds() throws {
        let prefixData1 = GeneralPrefixData(
            chainId: BigInt(23448594291968334),  // SN_MAIN
            tongoAddress: Self.TEST_TONGO_ADDRESS
        )

        let prefixData2 = GeneralPrefixData(
            chainId: BigInt("1536727068981429685601"),  // SN_SEPOLIA
            tongoAddress: Self.TEST_TONGO_ADDRESS
        )

        let result1 = try proveRollover(
            privateKey: Self.TEST_PRIVATE_KEY,
            nonce: Self.TEST_NONCE,
            prefixData: prefixData1
        )

        let result2 = try proveRollover(
            privateKey: Self.TEST_PRIVATE_KEY,
            nonce: Self.TEST_NONCE,
            prefixData: prefixData2
        )

        // Same key and nonce but different chain IDs
        #expect(result1.inputs.y == result2.inputs.y)
        #expect(result1.inputs.nonce == result2.inputs.nonce)
        #expect(result1.inputs.prefixData.chainId != result2.inputs.prefixData.chainId)

        // Different chain IDs should produce different proofs
        #expect(result1.proof.sx != result2.proof.sx)
    }

    /// Test rollover proof non-determinism
    /// POE uses random values, so same inputs produce different proofs
    @Test func rolloverProofNonDeterminism() throws {
        let prefixData = GeneralPrefixData(
            chainId: Self.TEST_CHAIN_ID,
            tongoAddress: Self.TEST_TONGO_ADDRESS
        )

        let result1 = try proveRollover(
            privateKey: Self.TEST_PRIVATE_KEY,
            nonce: Self.TEST_NONCE,
            prefixData: prefixData
        )

        let result2 = try proveRollover(
            privateKey: Self.TEST_PRIVATE_KEY,
            nonce: Self.TEST_NONCE,
            prefixData: prefixData
        )

        // Same inputs
        #expect(result1.inputs.y == result2.inputs.y)
        #expect(result1.inputs.nonce == result2.inputs.nonce)

        // But different proofs due to random nonces
        #expect(result1.proof.Ax != result2.proof.Ax)
        #expect(result1.proof.sx != result2.proof.sx)

        // Both should verify
        #expect(try verifyRollover(inputs: result1.inputs, proof: result1.proof))
        #expect(try verifyRollover(inputs: result2.inputs, proof: result2.proof))
    }

    /// Test rollover with large nonce
    @Test func rolloverProofLargeNonce() throws {
        let largeNonce = BigInt("999999999999999999999999")
        let prefixData = GeneralPrefixData(
            chainId: Self.TEST_CHAIN_ID,
            tongoAddress: Self.TEST_TONGO_ADDRESS
        )

        let result = try proveRollover(
            privateKey: Self.TEST_PRIVATE_KEY,
            nonce: largeNonce,
            prefixData: prefixData
        )

        #expect(result.inputs.nonce == largeNonce)
        #expect(try verifyRollover(inputs: result.inputs, proof: result.proof))
    }

    /// Test rollover with zero nonce
    @Test func rolloverProofZeroNonce() throws {
        let prefixData = GeneralPrefixData(
            chainId: Self.TEST_CHAIN_ID,
            tongoAddress: Self.TEST_TONGO_ADDRESS
        )

        let result = try proveRollover(
            privateKey: Self.TEST_PRIVATE_KEY,
            nonce: BigInt(0),
            prefixData: prefixData
        )

        #expect(result.inputs.nonce == BigInt(0))
        #expect(try verifyRollover(inputs: result.inputs, proof: result.proof))
    }
}
