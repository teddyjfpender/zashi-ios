import Testing
import BigInt
@testable import Tongo
@testable import SHE

/**
 * Ragequit Prover Tests
 * Validates ragequit operation proofs (withdraw all funds, no range proof needed)
 * Reference: typescript-reference/tongo-sdk/src/provers/ragequit.ts
 */

struct RagequitProverTests {

    /// Test constants
    static let TEST_PRIVATE_KEY = BigInt(290820943832)
    static let TEST_CHAIN_ID = BigInt(23448594291968334)
    static let TEST_TONGO_ADDRESS = BigInt("123456789abcdef", radix: 16)!
    static let TEST_NONCE = BigInt(42)
    static let TEST_TO_ADDRESS = BigInt("deadbeef", radix: 16)!
    static let INITIAL_BALANCE = BigInt(1000)

    /// Test InputsRagequit structure
    @Test func ragequitInputsCreation() {
        let publicKey = GENERATOR.multiply(Self.TEST_PRIVATE_KEY)
        let cipherBalance = createCipherBalance(
            y: publicKey,
            amount: Self.INITIAL_BALANCE,
            random: BigInt(12345)
        )
        let prefixData = GeneralPrefixData(
            chainId: Self.TEST_CHAIN_ID,
            tongoAddress: Self.TEST_TONGO_ADDRESS
        )

        let inputs = InputsRagequit(
            y: publicKey,
            nonce: Self.TEST_NONCE,
            to: Self.TEST_TO_ADDRESS,
            amount: Self.INITIAL_BALANCE,
            currentBalance: cipherBalance,
            prefixData: prefixData
        )

        #expect(inputs.y == publicKey)
        #expect(inputs.nonce == Self.TEST_NONCE)
        #expect(inputs.to == Self.TEST_TO_ADDRESS)
        #expect(inputs.amount == Self.INITIAL_BALANCE)
    }

    /// Test ProofOfRagequit structure
    @Test func proofOfRagequitStructure() {
        let proof = ProofOfRagequit(
            Ax: GENERATOR,
            AR: GENERATOR.multiply(BigInt(2)),
            sx: BigInt(100)
        )

        #expect(proof.Ax == GENERATOR)
        #expect(proof.AR == GENERATOR.multiply(BigInt(2)))
        #expect(proof.sx == BigInt(100))
    }

    /// Test complete ragequit proof flow
    @Test func completeRagequitProofFlow() throws {
        let prefixData = GeneralPrefixData(
            chainId: Self.TEST_CHAIN_ID,
            tongoAddress: Self.TEST_TONGO_ADDRESS
        )

        // Create initial balance
        let initialRandom = BigInt(98765)
        let publicKey = GENERATOR.multiply(Self.TEST_PRIVATE_KEY)
        let initialCipherBalance = createCipherBalance(
            y: publicKey,
            amount: Self.INITIAL_BALANCE,
            random: initialRandom
        )

        let result = try proveRagequit(
            privateKey: Self.TEST_PRIVATE_KEY,
            initialCipherBalance: initialCipherBalance,
            nonce: Self.TEST_NONCE,
            to: Self.TEST_TO_ADDRESS,
            fullAmount: Self.INITIAL_BALANCE,
            prefixData: prefixData
        )

        // Verify structure
        let expectedPublicKey = GENERATOR.multiply(Self.TEST_PRIVATE_KEY)
        #expect(result.inputs.y == expectedPublicKey)
        #expect(result.inputs.nonce == Self.TEST_NONCE)
        #expect(result.inputs.amount == Self.INITIAL_BALANCE)
        #expect(result.inputs.to == Self.TEST_TO_ADDRESS)

        // Verify proof
        let valid = try verifyRagequit(inputs: result.inputs, proof: result.proof)
        #expect(valid == true)
    }

    /// Test ragequit with small balance
    @Test func ragequitSmallBalance() throws {
        let prefixData = GeneralPrefixData(
            chainId: Self.TEST_CHAIN_ID,
            tongoAddress: Self.TEST_TONGO_ADDRESS
        )

        let smallBalance = BigInt(10)
        let publicKey = GENERATOR.multiply(Self.TEST_PRIVATE_KEY)
        let initialCipherBalance = createCipherBalance(
            y: publicKey,
            amount: smallBalance,
            random: BigInt(54321)
        )

        let result = try proveRagequit(
            privateKey: Self.TEST_PRIVATE_KEY,
            initialCipherBalance: initialCipherBalance,
            nonce: Self.TEST_NONCE,
            to: Self.TEST_TO_ADDRESS,
            fullAmount: smallBalance,
            prefixData: prefixData
        )

        #expect(try verifyRagequit(inputs: result.inputs, proof: result.proof))
    }

    /// Test ragequit with large balance
    @Test func ragequitLargeBalance() throws {
        let prefixData = GeneralPrefixData(
            chainId: Self.TEST_CHAIN_ID,
            tongoAddress: Self.TEST_TONGO_ADDRESS
        )

        let largeBalance = BigInt("999999999999999")
        let publicKey = GENERATOR.multiply(Self.TEST_PRIVATE_KEY)
        let initialCipherBalance = createCipherBalance(
            y: publicKey,
            amount: largeBalance,
            random: BigInt(11111)
        )

        let result = try proveRagequit(
            privateKey: Self.TEST_PRIVATE_KEY,
            initialCipherBalance: initialCipherBalance,
            nonce: Self.TEST_NONCE,
            to: Self.TEST_TO_ADDRESS,
            fullAmount: largeBalance,
            prefixData: prefixData
        )

        #expect(try verifyRagequit(inputs: result.inputs, proof: result.proof))
    }

    /// Test ragequit with invalid stored balance
    @Test func ragequitInvalidStoredBalance() {
        let prefixData = GeneralPrefixData(
            chainId: Self.TEST_CHAIN_ID,
            tongoAddress: Self.TEST_TONGO_ADDRESS
        )

        let publicKey = GENERATOR.multiply(Self.TEST_PRIVATE_KEY)
        // Create cipher balance with wrong amount
        let wrongCipherBalance = createCipherBalance(
            y: publicKey,
            amount: BigInt(500),  // Different from claimed amount
            random: BigInt(77777)
        )

        #expect(throws: TongoError.self) {
            _ = try proveRagequit(
                privateKey: Self.TEST_PRIVATE_KEY,
                initialCipherBalance: wrongCipherBalance,
                nonce: Self.TEST_NONCE,
                to: Self.TEST_TO_ADDRESS,
                fullAmount: Self.INITIAL_BALANCE,  // Claims 1000 but balance is 500
                prefixData: prefixData
            )
        }
    }

    /// Test different ragequits produce different proofs
    @Test func ragequitProofDifferentAmounts() throws {
        let prefixData = GeneralPrefixData(
            chainId: Self.TEST_CHAIN_ID,
            tongoAddress: Self.TEST_TONGO_ADDRESS
        )

        let publicKey = GENERATOR.multiply(Self.TEST_PRIVATE_KEY)

        // First ragequit with amount 100
        let balance1 = BigInt(100)
        let cipherBalance1 = createCipherBalance(
            y: publicKey,
            amount: balance1,
            random: BigInt(33333)
        )

        let result1 = try proveRagequit(
            privateKey: Self.TEST_PRIVATE_KEY,
            initialCipherBalance: cipherBalance1,
            nonce: Self.TEST_NONCE,
            to: Self.TEST_TO_ADDRESS,
            fullAmount: balance1,
            prefixData: prefixData
        )

        // Second ragequit with amount 200
        let balance2 = BigInt(200)
        let cipherBalance2 = createCipherBalance(
            y: publicKey,
            amount: balance2,
            random: BigInt(44444)
        )

        let result2 = try proveRagequit(
            privateKey: Self.TEST_PRIVATE_KEY,
            initialCipherBalance: cipherBalance2,
            nonce: Self.TEST_NONCE,
            to: Self.TEST_TO_ADDRESS,
            fullAmount: balance2,
            prefixData: prefixData
        )

        // Different amounts should produce different inputs
        #expect(result1.inputs.amount != result2.inputs.amount)

        // Both should verify
        #expect(try verifyRagequit(inputs: result1.inputs, proof: result1.proof))
        #expect(try verifyRagequit(inputs: result2.inputs, proof: result2.proof))
    }

    /// Test ragequit to different addresses
    @Test func ragequitToDifferentAddresses() throws {
        let prefixData = GeneralPrefixData(
            chainId: Self.TEST_CHAIN_ID,
            tongoAddress: Self.TEST_TONGO_ADDRESS
        )

        let publicKey = GENERATOR.multiply(Self.TEST_PRIVATE_KEY)
        let initialCipherBalance = createCipherBalance(
            y: publicKey,
            amount: Self.INITIAL_BALANCE,
            random: BigInt(55555)
        )

        let address1 = BigInt("cafe", radix: 16)!
        let address2 = BigInt("beef", radix: 16)!

        let result1 = try proveRagequit(
            privateKey: Self.TEST_PRIVATE_KEY,
            initialCipherBalance: initialCipherBalance,
            nonce: Self.TEST_NONCE,
            to: address1,
            fullAmount: Self.INITIAL_BALANCE,
            prefixData: prefixData
        )

        let result2 = try proveRagequit(
            privateKey: Self.TEST_PRIVATE_KEY,
            initialCipherBalance: initialCipherBalance,
            nonce: Self.TEST_NONCE,
            to: address2,
            fullAmount: Self.INITIAL_BALANCE,
            prefixData: prefixData
        )

        #expect(result1.inputs.to == address1)
        #expect(result2.inputs.to == address2)
        #expect(result1.inputs.to != result2.inputs.to)

        #expect(try verifyRagequit(inputs: result1.inputs, proof: result1.proof))
        #expect(try verifyRagequit(inputs: result2.inputs, proof: result2.proof))
    }

    /// Test new balance is zero after ragequit
    @Test func ragequitNewBalanceZero() throws {
        let prefixData = GeneralPrefixData(
            chainId: Self.TEST_CHAIN_ID,
            tongoAddress: Self.TEST_TONGO_ADDRESS
        )

        let publicKey = GENERATOR.multiply(Self.TEST_PRIVATE_KEY)
        let initialCipherBalance = createCipherBalance(
            y: publicKey,
            amount: Self.INITIAL_BALANCE,
            random: BigInt(66666)
        )

        let result = try proveRagequit(
            privateKey: Self.TEST_PRIVATE_KEY,
            initialCipherBalance: initialCipherBalance,
            nonce: Self.TEST_NONCE,
            to: Self.TEST_TO_ADDRESS,
            fullAmount: Self.INITIAL_BALANCE,
            prefixData: prefixData
        )

        // Decrypt new balance to verify it's zero
        let L = result.newBalance.L
        let R = result.newBalance.R
        let decrypted = L.subtract(R.multiplyUnsafe(Self.TEST_PRIVATE_KEY))
        let expectedPoint = GENERATOR.multiplyUnsafe(BigInt(0))  // Zero balance

        #expect(decrypted == expectedPoint)
    }

    /// Test ragequit proof non-determinism
    @Test func ragequitProofNonDeterminism() throws {
        let prefixData = GeneralPrefixData(
            chainId: Self.TEST_CHAIN_ID,
            tongoAddress: Self.TEST_TONGO_ADDRESS
        )

        let publicKey = GENERATOR.multiply(Self.TEST_PRIVATE_KEY)
        let initialCipherBalance = createCipherBalance(
            y: publicKey,
            amount: Self.INITIAL_BALANCE,
            random: BigInt(77777)
        )

        let result1 = try proveRagequit(
            privateKey: Self.TEST_PRIVATE_KEY,
            initialCipherBalance: initialCipherBalance,
            nonce: Self.TEST_NONCE,
            to: Self.TEST_TO_ADDRESS,
            fullAmount: Self.INITIAL_BALANCE,
            prefixData: prefixData
        )

        let result2 = try proveRagequit(
            privateKey: Self.TEST_PRIVATE_KEY,
            initialCipherBalance: initialCipherBalance,
            nonce: Self.TEST_NONCE,
            to: Self.TEST_TO_ADDRESS,
            fullAmount: Self.INITIAL_BALANCE,
            prefixData: prefixData
        )

        // Same inputs but different proofs due to random nonces
        #expect(result1.inputs.y == result2.inputs.y)
        #expect(result1.inputs.amount == result2.inputs.amount)
        #expect(result1.proof.Ax != result2.proof.Ax)
        #expect(result1.proof.sx != result2.proof.sx)

        // Both should verify
        #expect(try verifyRagequit(inputs: result1.inputs, proof: result1.proof))
        #expect(try verifyRagequit(inputs: result2.inputs, proof: result2.proof))
    }

    /// Test ragequit with different nonces
    @Test func ragequitDifferentNonces() throws {
        let prefixData = GeneralPrefixData(
            chainId: Self.TEST_CHAIN_ID,
            tongoAddress: Self.TEST_TONGO_ADDRESS
        )

        let publicKey = GENERATOR.multiply(Self.TEST_PRIVATE_KEY)
        let initialCipherBalance = createCipherBalance(
            y: publicKey,
            amount: Self.INITIAL_BALANCE,
            random: BigInt(88888)
        )

        let result1 = try proveRagequit(
            privateKey: Self.TEST_PRIVATE_KEY,
            initialCipherBalance: initialCipherBalance,
            nonce: BigInt(10),
            to: Self.TEST_TO_ADDRESS,
            fullAmount: Self.INITIAL_BALANCE,
            prefixData: prefixData
        )

        let result2 = try proveRagequit(
            privateKey: Self.TEST_PRIVATE_KEY,
            initialCipherBalance: initialCipherBalance,
            nonce: BigInt(20),
            to: Self.TEST_TO_ADDRESS,
            fullAmount: Self.INITIAL_BALANCE,
            prefixData: prefixData
        )

        #expect(result1.inputs.nonce != result2.inputs.nonce)
        #expect(result1.proof.sx != result2.proof.sx)  // Different challenge

        #expect(try verifyRagequit(inputs: result1.inputs, proof: result1.proof))
        #expect(try verifyRagequit(inputs: result2.inputs, proof: result2.proof))
    }
}
