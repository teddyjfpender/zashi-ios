import Testing
import BigInt
@testable import Tongo
@testable import SHE

/**
 * Withdraw Prover Tests
 * Validates withdraw operation proofs (POE + POE2 + Range)
 * Reference: typescript-reference/tongo-sdk/src/provers/withdraw.ts
 */

struct WithdrawProverTests {

    /// Test constants
    static let TEST_PRIVATE_KEY = BigInt(290820943832)
    static let TEST_CHAIN_ID = BigInt(23448594291968334)
    static let TEST_TONGO_ADDRESS = BigInt("123456789abcdef", radix: 16)!
    static let TEST_NONCE = BigInt(42)
    static let TEST_TO_ADDRESS = BigInt("deadbeef", radix: 16)!
    static let INITIAL_BALANCE = BigInt(1000)
    static let WITHDRAW_AMOUNT = BigInt(300)
    static let BIT_SIZE = 16  // Use 16-bit for faster tests

    /// Test InputsWithdraw structure
    @Test func withdrawInputsCreation() {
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

        let inputs = InputsWithdraw(
            y: publicKey,
            nonce: Self.TEST_NONCE,
            to: Self.TEST_TO_ADDRESS,
            amount: Self.WITHDRAW_AMOUNT,
            currentBalance: cipherBalance,
            bitSize: Self.BIT_SIZE,
            prefixData: prefixData
        )

        #expect(inputs.y == publicKey)
        #expect(inputs.nonce == Self.TEST_NONCE)
        #expect(inputs.to == Self.TEST_TO_ADDRESS)
        #expect(inputs.amount == Self.WITHDRAW_AMOUNT)
        #expect(inputs.bitSize == Self.BIT_SIZE)
    }

    /// Test ProofOfWithdraw structure
    @Test func proofOfWithdrawStructure() {
        let commitments = [GENERATOR, GENERATOR.multiply(BigInt(2))]
        let proofs = [
            ProofOfBit(
                A0: GENERATOR,
                A1: GENERATOR.multiply(BigInt(2)),
                c0: BigInt(10),
                s0: BigInt(20),
                s1: BigInt(30)
            )
        ]
        let range = Range(commitments: commitments, proofs: proofs)

        let proof = ProofOfWithdraw(
            Ax: GENERATOR,
            Ar: GENERATOR.multiply(BigInt(2)),
            A: GENERATOR.multiply(BigInt(3)),
            Av: GENERATOR.multiply(BigInt(4)),
            sx: BigInt(100),
            sb: BigInt(200),
            sr: BigInt(300),
            Raux: GENERATOR.multiply(BigInt(5)),
            range: range
        )

        #expect(proof.Ax == GENERATOR)
        #expect(proof.sx == BigInt(100))
        #expect(proof.sb == BigInt(200))
        #expect(proof.sr == BigInt(300))
        #expect(proof.range.proofs.count == 1)
    }

    /// Test complete withdraw proof flow
    @Test func completeWithdrawProofFlow() throws {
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

        let result = try proveWithdraw(
            privateKey: Self.TEST_PRIVATE_KEY,
            initialBalance: Self.INITIAL_BALANCE,
            amount: Self.WITHDRAW_AMOUNT,
            to: Self.TEST_TO_ADDRESS,
            initialCipherBalance: initialCipherBalance,
            nonce: Self.TEST_NONCE,
            bitSize: Self.BIT_SIZE,
            prefixData: prefixData
        )

        // Verify structure
        let expectedPublicKey = GENERATOR.multiply(Self.TEST_PRIVATE_KEY)
        #expect(result.inputs.y == expectedPublicKey)
        #expect(result.inputs.nonce == Self.TEST_NONCE)
        #expect(result.inputs.amount == Self.WITHDRAW_AMOUNT)
        #expect(result.inputs.to == Self.TEST_TO_ADDRESS)
        #expect(result.proof.range.commitments.count == Self.BIT_SIZE)
        #expect(result.proof.range.proofs.count == Self.BIT_SIZE)

        // Verify proof
        let valid = try verifyWithdraw(inputs: result.inputs, proof: result.proof)
        #expect(valid == true)
    }

    /// Test withdraw with minimum amount
    @Test func withdrawMinimumAmount() throws {
        let prefixData = GeneralPrefixData(
            chainId: Self.TEST_CHAIN_ID,
            tongoAddress: Self.TEST_TONGO_ADDRESS
        )

        let initialBalance = BigInt(100)
        let withdrawAmount = BigInt(1)  // Minimum withdrawal
        let publicKey = GENERATOR.multiply(Self.TEST_PRIVATE_KEY)
        let initialCipherBalance = createCipherBalance(
            y: publicKey,
            amount: initialBalance,
            random: BigInt(54321)
        )

        let result = try proveWithdraw(
            privateKey: Self.TEST_PRIVATE_KEY,
            initialBalance: initialBalance,
            amount: withdrawAmount,
            to: Self.TEST_TO_ADDRESS,
            initialCipherBalance: initialCipherBalance,
            nonce: Self.TEST_NONCE,
            bitSize: 16,
            prefixData: prefixData
        )

        #expect(try verifyWithdraw(inputs: result.inputs, proof: result.proof))
    }

    /// Test withdraw with maximum possible amount
    @Test func withdrawMaximumAmount() throws {
        let prefixData = GeneralPrefixData(
            chainId: Self.TEST_CHAIN_ID,
            tongoAddress: Self.TEST_TONGO_ADDRESS
        )

        let initialBalance = BigInt(1000)
        let withdrawAmount = BigInt(999)  // Leave 1 remaining
        let publicKey = GENERATOR.multiply(Self.TEST_PRIVATE_KEY)
        let initialCipherBalance = createCipherBalance(
            y: publicKey,
            amount: initialBalance,
            random: BigInt(11111)
        )

        let result = try proveWithdraw(
            privateKey: Self.TEST_PRIVATE_KEY,
            initialBalance: initialBalance,
            amount: withdrawAmount,
            to: Self.TEST_TO_ADDRESS,
            initialCipherBalance: initialCipherBalance,
            nonce: Self.TEST_NONCE,
            bitSize: 16,
            prefixData: prefixData
        )

        #expect(try verifyWithdraw(inputs: result.inputs, proof: result.proof))
    }

    /// Test withdraw validation: amount > balance should fail
    @Test func withdrawExceedsBalance() {
        let prefixData = GeneralPrefixData(
            chainId: Self.TEST_CHAIN_ID,
            tongoAddress: Self.TEST_TONGO_ADDRESS
        )

        let initialBalance = BigInt(100)
        let withdrawAmount = BigInt(200)  // More than balance
        let publicKey = GENERATOR.multiply(Self.TEST_PRIVATE_KEY)
        let initialCipherBalance = createCipherBalance(
            y: publicKey,
            amount: initialBalance,
            random: BigInt(99999)
        )

        // Should throw OutOfRangeError because remaining balance would be negative
        #expect(throws: OutOfRangeError.self) {
            _ = try proveWithdraw(
                privateKey: Self.TEST_PRIVATE_KEY,
                initialBalance: initialBalance,
                amount: withdrawAmount,
                to: Self.TEST_TO_ADDRESS,
                initialCipherBalance: initialCipherBalance,
                nonce: Self.TEST_NONCE,
                bitSize: Self.BIT_SIZE,
                prefixData: prefixData
            )
        }
    }

    /// Test withdraw with invalid stored balance
    @Test func withdrawInvalidStoredBalance() {
        let prefixData = GeneralPrefixData(
            chainId: Self.TEST_CHAIN_ID,
            tongoAddress: Self.TEST_TONGO_ADDRESS
        )

        let publicKey = GENERATOR.multiply(Self.TEST_PRIVATE_KEY)
        // Create cipher balance with wrong amount
        let wrongCipherBalance = createCipherBalance(
            y: publicKey,
            amount: BigInt(500),  // Different from claimed balance
            random: BigInt(77777)
        )

        #expect(throws: TongoError.self) {
            _ = try proveWithdraw(
                privateKey: Self.TEST_PRIVATE_KEY,
                initialBalance: Self.INITIAL_BALANCE,  // Claims 1000
                amount: Self.WITHDRAW_AMOUNT,
                to: Self.TEST_TO_ADDRESS,
                initialCipherBalance: wrongCipherBalance,  // But actually 500
                nonce: Self.TEST_NONCE,
                bitSize: Self.BIT_SIZE,
                prefixData: prefixData
            )
        }
    }

    /// Test different withdrawals produce different proofs
    @Test func withdrawProofDifferentAmounts() throws {
        let prefixData = GeneralPrefixData(
            chainId: Self.TEST_CHAIN_ID,
            tongoAddress: Self.TEST_TONGO_ADDRESS
        )

        let publicKey = GENERATOR.multiply(Self.TEST_PRIVATE_KEY)
        let initialCipherBalance = createCipherBalance(
            y: publicKey,
            amount: Self.INITIAL_BALANCE,
            random: BigInt(33333)
        )

        let result1 = try proveWithdraw(
            privateKey: Self.TEST_PRIVATE_KEY,
            initialBalance: Self.INITIAL_BALANCE,
            amount: BigInt(100),
            to: Self.TEST_TO_ADDRESS,
            initialCipherBalance: initialCipherBalance,
            nonce: Self.TEST_NONCE,
            bitSize: Self.BIT_SIZE,
            prefixData: prefixData
        )

        let result2 = try proveWithdraw(
            privateKey: Self.TEST_PRIVATE_KEY,
            initialBalance: Self.INITIAL_BALANCE,
            amount: BigInt(200),
            to: Self.TEST_TO_ADDRESS,
            initialCipherBalance: initialCipherBalance,
            nonce: Self.TEST_NONCE,
            bitSize: Self.BIT_SIZE,
            prefixData: prefixData
        )

        // Different amounts should produce different range proofs
        #expect(result1.inputs.amount != result2.inputs.amount)

        // Both should verify
        #expect(try verifyWithdraw(inputs: result1.inputs, proof: result1.proof))
        #expect(try verifyWithdraw(inputs: result2.inputs, proof: result2.proof))
    }

    /// Test withdraw to different addresses
    @Test func withdrawToDifferentAddresses() throws {
        let prefixData = GeneralPrefixData(
            chainId: Self.TEST_CHAIN_ID,
            tongoAddress: Self.TEST_TONGO_ADDRESS
        )

        let publicKey = GENERATOR.multiply(Self.TEST_PRIVATE_KEY)
        let initialCipherBalance = createCipherBalance(
            y: publicKey,
            amount: Self.INITIAL_BALANCE,
            random: BigInt(44444)
        )

        let address1 = BigInt("cafe", radix: 16)!
        let address2 = BigInt("beef", radix: 16)!

        let result1 = try proveWithdraw(
            privateKey: Self.TEST_PRIVATE_KEY,
            initialBalance: Self.INITIAL_BALANCE,
            amount: Self.WITHDRAW_AMOUNT,
            to: address1,
            initialCipherBalance: initialCipherBalance,
            nonce: Self.TEST_NONCE,
            bitSize: Self.BIT_SIZE,
            prefixData: prefixData
        )

        let result2 = try proveWithdraw(
            privateKey: Self.TEST_PRIVATE_KEY,
            initialBalance: Self.INITIAL_BALANCE,
            amount: Self.WITHDRAW_AMOUNT,
            to: address2,
            initialCipherBalance: initialCipherBalance,
            nonce: Self.TEST_NONCE,
            bitSize: Self.BIT_SIZE,
            prefixData: prefixData
        )

        #expect(result1.inputs.to == address1)
        #expect(result2.inputs.to == address2)
        #expect(result1.inputs.to != result2.inputs.to)

        #expect(try verifyWithdraw(inputs: result1.inputs, proof: result1.proof))
        #expect(try verifyWithdraw(inputs: result2.inputs, proof: result2.proof))
    }

    /// Test new balance computation
    @Test func withdrawNewBalanceCorrect() throws {
        let prefixData = GeneralPrefixData(
            chainId: Self.TEST_CHAIN_ID,
            tongoAddress: Self.TEST_TONGO_ADDRESS
        )

        let initialBalance = BigInt(1000)
        let withdrawAmount = BigInt(300)
        let expectedLeft = BigInt(700)

        let publicKey = GENERATOR.multiply(Self.TEST_PRIVATE_KEY)
        let initialCipherBalance = createCipherBalance(
            y: publicKey,
            amount: initialBalance,
            random: BigInt(55555)
        )

        let result = try proveWithdraw(
            privateKey: Self.TEST_PRIVATE_KEY,
            initialBalance: initialBalance,
            amount: withdrawAmount,
            to: Self.TEST_TO_ADDRESS,
            initialCipherBalance: initialCipherBalance,
            nonce: Self.TEST_NONCE,
            bitSize: Self.BIT_SIZE,
            prefixData: prefixData
        )

        // Decrypt new balance to verify it's correct
        let L = result.newBalance.L
        let R = result.newBalance.R
        let decrypted = L.subtract(R.multiplyUnsafe(Self.TEST_PRIVATE_KEY))
        let expectedPoint = GENERATOR.multiplyUnsafe(expectedLeft)

        #expect(decrypted == expectedPoint)
    }

    /// Test withdraw proof non-determinism
    @Test func withdrawProofNonDeterminism() throws {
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

        let result1 = try proveWithdraw(
            privateKey: Self.TEST_PRIVATE_KEY,
            initialBalance: Self.INITIAL_BALANCE,
            amount: Self.WITHDRAW_AMOUNT,
            to: Self.TEST_TO_ADDRESS,
            initialCipherBalance: initialCipherBalance,
            nonce: Self.TEST_NONCE,
            bitSize: Self.BIT_SIZE,
            prefixData: prefixData
        )

        let result2 = try proveWithdraw(
            privateKey: Self.TEST_PRIVATE_KEY,
            initialBalance: Self.INITIAL_BALANCE,
            amount: Self.WITHDRAW_AMOUNT,
            to: Self.TEST_TO_ADDRESS,
            initialCipherBalance: initialCipherBalance,
            nonce: Self.TEST_NONCE,
            bitSize: Self.BIT_SIZE,
            prefixData: prefixData
        )

        // Same inputs but different proofs due to random nonces
        #expect(result1.inputs.y == result2.inputs.y)
        #expect(result1.inputs.amount == result2.inputs.amount)
        #expect(result1.proof.Ax != result2.proof.Ax)
        #expect(result1.proof.sx != result2.proof.sx)

        // Both should verify
        #expect(try verifyWithdraw(inputs: result1.inputs, proof: result1.proof))
        #expect(try verifyWithdraw(inputs: result2.inputs, proof: result2.proof))
    }
}
