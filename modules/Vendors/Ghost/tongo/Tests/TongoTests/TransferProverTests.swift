import Testing
import BigInt
@testable import Tongo
@testable import SHE

/**
 * Transfer Prover Tests
 * Validates transfer operation proofs (most complex: POE + POE2 + 2 Range proofs)
 * Reference: typescript-reference/tongo-sdk/src/provers/transfer.ts
 */

struct TransferProverTests {

    /// Test constants
    static let TEST_PRIVATE_KEY = BigInt(290820943832)
    static let TEST_RECEIVER_PRIVATE_KEY = BigInt(123987456321)
    static let TEST_CHAIN_ID = BigInt(23448594291968334)
    static let TEST_TONGO_ADDRESS = BigInt("123456789abcdef", radix: 16)!
    static let TEST_NONCE = BigInt(42)
    static let INITIAL_BALANCE = BigInt(200)
    static let TRANSFER_AMOUNT = BigInt(50)
    static let BIT_SIZE = 8  // Use 8-bit for faster tests

    /// Test InputsTransfer structure
    @Test func transferInputsCreation() {
        let from = GENERATOR.multiply(Self.TEST_PRIVATE_KEY)
        let to = GENERATOR.multiply(Self.TEST_RECEIVER_PRIVATE_KEY)
        let currentBalance = createCipherBalance(
            y: from,
            amount: Self.INITIAL_BALANCE,
            random: BigInt(12345)
        )
        let transferBalance = createCipherBalance(
            y: to,
            amount: Self.TRANSFER_AMOUNT,
            random: BigInt(54321)
        )
        let transferBalanceSelf = createCipherBalance(
            y: from,
            amount: Self.TRANSFER_AMOUNT,
            random: BigInt(54321)
        )
        let prefixData = GeneralPrefixData(
            chainId: Self.TEST_CHAIN_ID,
            tongoAddress: Self.TEST_TONGO_ADDRESS
        )

        let inputs = InputsTransfer(
            from: from,
            to: to,
            nonce: Self.TEST_NONCE,
            currentBalance: currentBalance,
            transferBalance: transferBalance,
            transferBalanceSelf: transferBalanceSelf,
            bitSize: Self.BIT_SIZE,
            prefixData: prefixData
        )

        #expect(inputs.from == from)
        #expect(inputs.to == to)
        #expect(inputs.nonce == Self.TEST_NONCE)
        #expect(inputs.bitSize == Self.BIT_SIZE)
    }

    /// Test ProofOfTransfer structure
    @Test func proofOfTransferStructure() {
        let range = Range(
            commitments: [GENERATOR],
            proofs: [ProofOfBit(
                A0: GENERATOR,
                A1: GENERATOR.multiply(BigInt(2)),
                c0: BigInt(1),
                s0: BigInt(2),
                s1: BigInt(3)
            )]
        )

        let proof = ProofOfTransfer(
            Ax: GENERATOR,
            Ar: GENERATOR.multiply(BigInt(2)),
            Ar2: GENERATOR.multiply(BigInt(3)),
            Ab: GENERATOR.multiply(BigInt(4)),
            Ab2: GENERATOR.multiply(BigInt(5)),
            Av: GENERATOR.multiply(BigInt(6)),
            Av2: GENERATOR.multiply(BigInt(7)),
            Abar: GENERATOR.multiply(BigInt(8)),
            sx: BigInt(100),
            sr: BigInt(200),
            sb: BigInt(300),
            sb2: BigInt(400),
            sr2: BigInt(500),
            Raux: GENERATOR.multiply(BigInt(9)),
            range: range,
            Raux2: GENERATOR.multiply(BigInt(10)),
            range2: range
        )

        #expect(proof.Ax == GENERATOR)
        #expect(proof.sx == BigInt(100))
        #expect(proof.range.proofs.count == 1)
        #expect(proof.range2.proofs.count == 1)
    }

    /// Test complete transfer proof flow
    @Test func completeTransferProofFlow() throws {
        let prefixData = GeneralPrefixData(
            chainId: Self.TEST_CHAIN_ID,
            tongoAddress: Self.TEST_TONGO_ADDRESS
        )

        let to = GENERATOR.multiply(Self.TEST_RECEIVER_PRIVATE_KEY)
        let from = GENERATOR.multiply(Self.TEST_PRIVATE_KEY)
        let initialCipherBalance = createCipherBalance(
            y: from,
            amount: Self.INITIAL_BALANCE,
            random: BigInt(98765)
        )

        let result = try proveTransfer(
            privateKey: Self.TEST_PRIVATE_KEY,
            to: to,
            initialBalance: Self.INITIAL_BALANCE,
            amountToTransfer: Self.TRANSFER_AMOUNT,
            initialCipherBalance: initialCipherBalance,
            nonce: Self.TEST_NONCE,
            bitSize: Self.BIT_SIZE,
            prefixData: prefixData
        )

        // Verify structure
        #expect(result.inputs.from == from)
        #expect(result.inputs.to == to)
        #expect(result.proof.range.commitments.count == Self.BIT_SIZE)
        #expect(result.proof.range2.commitments.count == Self.BIT_SIZE)

        // Verify proof
        let valid = try verifyTransfer(inputs: result.inputs, proof: result.proof)
        #expect(valid == true)
    }

    /// Test transfer with minimum amount
    @Test func transferMinimumAmount() throws {
        let prefixData = GeneralPrefixData(
            chainId: Self.TEST_CHAIN_ID,
            tongoAddress: Self.TEST_TONGO_ADDRESS
        )

        let to = GENERATOR.multiply(Self.TEST_RECEIVER_PRIVATE_KEY)
        let from = GENERATOR.multiply(Self.TEST_PRIVATE_KEY)
        let initialBalance = BigInt(100)
        let transferAmount = BigInt(1)  // Minimum transfer

        let initialCipherBalance = createCipherBalance(
            y: from,
            amount: initialBalance,
            random: BigInt(54321)
        )

        let result = try proveTransfer(
            privateKey: Self.TEST_PRIVATE_KEY,
            to: to,
            initialBalance: initialBalance,
            amountToTransfer: transferAmount,
            initialCipherBalance: initialCipherBalance,
            nonce: Self.TEST_NONCE,
            bitSize: Self.BIT_SIZE,
            prefixData: prefixData
        )

        #expect(try verifyTransfer(inputs: result.inputs, proof: result.proof))
    }

    /// Test transfer with maximum possible amount
    @Test func transferMaximumAmount() throws {
        let prefixData = GeneralPrefixData(
            chainId: Self.TEST_CHAIN_ID,
            tongoAddress: Self.TEST_TONGO_ADDRESS
        )

        let to = GENERATOR.multiply(Self.TEST_RECEIVER_PRIVATE_KEY)
        let from = GENERATOR.multiply(Self.TEST_PRIVATE_KEY)
        let initialBalance = BigInt(200)
        let transferAmount = BigInt(199)  // Leave 1 remaining

        let initialCipherBalance = createCipherBalance(
            y: from,
            amount: initialBalance,
            random: BigInt(11111)
        )

        let result = try proveTransfer(
            privateKey: Self.TEST_PRIVATE_KEY,
            to: to,
            initialBalance: initialBalance,
            amountToTransfer: transferAmount,
            initialCipherBalance: initialCipherBalance,
            nonce: Self.TEST_NONCE,
            bitSize: Self.BIT_SIZE,
            prefixData: prefixData
        )

        #expect(try verifyTransfer(inputs: result.inputs, proof: result.proof))
    }

    /// Test transfer exceeds balance should fail
    @Test func transferExceedsBalance() {
        let prefixData = GeneralPrefixData(
            chainId: Self.TEST_CHAIN_ID,
            tongoAddress: Self.TEST_TONGO_ADDRESS
        )

        let to = GENERATOR.multiply(Self.TEST_RECEIVER_PRIVATE_KEY)
        let from = GENERATOR.multiply(Self.TEST_PRIVATE_KEY)
        let initialBalance = BigInt(100)
        let transferAmount = BigInt(200)  // More than balance

        let initialCipherBalance = createCipherBalance(
            y: from,
            amount: initialBalance,
            random: BigInt(99999)
        )

        #expect(throws: OutOfRangeError.self) {
            _ = try proveTransfer(
                privateKey: Self.TEST_PRIVATE_KEY,
                to: to,
                initialBalance: initialBalance,
                amountToTransfer: transferAmount,
                initialCipherBalance: initialCipherBalance,
                nonce: Self.TEST_NONCE,
                bitSize: Self.BIT_SIZE,
                prefixData: prefixData
            )
        }
    }

    /// Test new balance computation
    @Test func transferNewBalanceCorrect() throws {
        let prefixData = GeneralPrefixData(
            chainId: Self.TEST_CHAIN_ID,
            tongoAddress: Self.TEST_TONGO_ADDRESS
        )

        let to = GENERATOR.multiply(Self.TEST_RECEIVER_PRIVATE_KEY)
        let from = GENERATOR.multiply(Self.TEST_PRIVATE_KEY)
        let initialBalance = BigInt(200)
        let transferAmount = BigInt(50)
        let expectedLeft = BigInt(150)

        let initialCipherBalance = createCipherBalance(
            y: from,
            amount: initialBalance,
            random: BigInt(55555)
        )

        let result = try proveTransfer(
            privateKey: Self.TEST_PRIVATE_KEY,
            to: to,
            initialBalance: initialBalance,
            amountToTransfer: transferAmount,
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

    /// Test transfer proof non-determinism
    @Test func transferProofNonDeterminism() throws {
        let prefixData = GeneralPrefixData(
            chainId: Self.TEST_CHAIN_ID,
            tongoAddress: Self.TEST_TONGO_ADDRESS
        )

        let to = GENERATOR.multiply(Self.TEST_RECEIVER_PRIVATE_KEY)
        let from = GENERATOR.multiply(Self.TEST_PRIVATE_KEY)
        let initialCipherBalance = createCipherBalance(
            y: from,
            amount: Self.INITIAL_BALANCE,
            random: BigInt(66666)
        )

        let result1 = try proveTransfer(
            privateKey: Self.TEST_PRIVATE_KEY,
            to: to,
            initialBalance: Self.INITIAL_BALANCE,
            amountToTransfer: Self.TRANSFER_AMOUNT,
            initialCipherBalance: initialCipherBalance,
            nonce: Self.TEST_NONCE,
            bitSize: Self.BIT_SIZE,
            prefixData: prefixData
        )

        let result2 = try proveTransfer(
            privateKey: Self.TEST_PRIVATE_KEY,
            to: to,
            initialBalance: Self.INITIAL_BALANCE,
            amountToTransfer: Self.TRANSFER_AMOUNT,
            initialCipherBalance: initialCipherBalance,
            nonce: Self.TEST_NONCE,
            bitSize: Self.BIT_SIZE,
            prefixData: prefixData
        )

        // Same inputs but different proofs due to random nonces
        #expect(result1.inputs.from == result2.inputs.from)
        #expect(result1.proof.Ax != result2.proof.Ax)

        // Both should verify
        #expect(try verifyTransfer(inputs: result1.inputs, proof: result1.proof))
        #expect(try verifyTransfer(inputs: result2.inputs, proof: result2.proof))
    }
}
