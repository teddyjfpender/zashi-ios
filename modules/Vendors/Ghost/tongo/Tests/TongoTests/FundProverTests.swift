import Testing
import BigInt
@testable import Tongo
@testable import SHE

/**
 * Fund Prover Tests
 * Validates POE-based fund operation proofs
 * Reference: typescript-reference/tongo-sdk/test/unit/fund.test.ts
 * Reference: typescript-reference/tongo-sdk/src/provers/fund.ts
 */

struct FundProverTests {

    // Test values from TypeScript test: fund.test.ts:9-16
    static let TEST_PRIVATE_KEY = BigInt(290820943832)
    static let TEST_NONCE = BigInt(1)
    static let INITIAL_BALANCE = BigInt(30)
    static let RANDOM_R = BigInt(31092830921839021)
    static let AMOUNT_TO_FUND = BigInt(100)
    static let CHAIN_ID = BigInt(1111)
    static let TONGO_ADDRESS = BigInt(22222)

    /// Test FundInputs creation
    @Test func fundInputsCreation() {
        let y = GENERATOR.multiply(Self.TEST_PRIVATE_KEY)
        let prefixData = GeneralPrefixData(
            chainId: Self.CHAIN_ID,
            tongoAddress: Self.TONGO_ADDRESS
        )

        let inputs = InputsFund(
            y: y,
            amount: Self.AMOUNT_TO_FUND,
            nonce: Self.TEST_NONCE,
            prefixData: prefixData
        )

        #expect(inputs.y == y)
        #expect(inputs.amount == Self.AMOUNT_TO_FUND)
        #expect(inputs.nonce == Self.TEST_NONCE)
    }

    /// Test ProofOfFund structure
    @Test func proofOfFundStructure() {
        let Ax = GENERATOR.multiply(BigInt(123))
        let sx = BigInt(456)

        let proof = ProofOfFund(Ax: Ax, sx: sx)

        #expect(proof.Ax == Ax)
        #expect(proof.sx == sx)
    }

    /// Test prefix computation for fund operation
    /// Reference: fund.ts:33-45
    @Test func prefixFundComputation() {
        let y = GENERATOR.multiply(Self.TEST_PRIVATE_KEY)
        let prefixData = GeneralPrefixData(
            chainId: Self.CHAIN_ID,
            tongoAddress: Self.TONGO_ADDRESS
        )

        let prefix = prefixFund(
            y: y,
            amount: Self.AMOUNT_TO_FUND,
            nonce: Self.TEST_NONCE,
            prefixData: prefixData
        )

        // Prefix should be deterministic
        let prefix2 = prefixFund(
            y: y,
            amount: Self.AMOUNT_TO_FUND,
            nonce: Self.TEST_NONCE,
            prefixData: prefixData
        )

        #expect(prefix == prefix2)
        #expect(prefix > 0)
    }

    /// Test complete fund proof generation and verification
    /// Reference: fund.test.ts:7-27
    @Test func completeFundProofFlow() throws {
        let publicKey = GENERATOR.multiply(Self.TEST_PRIVATE_KEY)
        let initialCipherBalance = createCipherBalance(
            y: publicKey,
            amount: Self.INITIAL_BALANCE,
            random: Self.RANDOM_R
        )

        let prefixData = GeneralPrefixData(
            chainId: Self.CHAIN_ID,
            tongoAddress: Self.TONGO_ADDRESS
        )

        // Generate proof
        let result = try proveFund(
            privateKey: Self.TEST_PRIVATE_KEY,
            amountToFund: Self.AMOUNT_TO_FUND,
            initialBalance: Self.INITIAL_BALANCE,
            initialCipherBalance: initialCipherBalance,
            nonce: Self.TEST_NONCE,
            prefixData: prefixData
        )

        // Verify proof structure
        #expect(result.proof.Ax != GENERATOR)  // Should be different
        #expect(result.proof.sx > 0)

        // Verify inputs match
        #expect(result.inputs.y == publicKey)
        #expect(result.inputs.amount == Self.AMOUNT_TO_FUND)
        #expect(result.inputs.nonce == Self.TEST_NONCE)

        // Verify new balance is computed correctly
        #expect(result.newBalance.L != initialCipherBalance.L)
        #expect(result.newBalance.R != initialCipherBalance.R)

        // Verify the proof
        try verifyFund(inputs: result.inputs, proof: result.proof)
    }

    /// Test fund proof with different private keys produces different proofs
    @Test func fundProofDifferentKeys() throws {
        let key1 = BigInt(111111)
        let key2 = BigInt(222222)

        let publicKey1 = GENERATOR.multiply(key1)
        let publicKey2 = GENERATOR.multiply(key2)

        let balance1 = createCipherBalance(y: publicKey1, amount: BigInt(50), random: BigInt(1000))
        let balance2 = createCipherBalance(y: publicKey2, amount: BigInt(50), random: BigInt(1000))

        let prefixData = GeneralPrefixData(chainId: BigInt(1), tongoAddress: BigInt(2))

        let result1 = try proveFund(
            privateKey: key1,
            amountToFund: BigInt(100),
            initialBalance: BigInt(50),
            initialCipherBalance: balance1,
            nonce: BigInt(1),
            prefixData: prefixData
        )

        let result2 = try proveFund(
            privateKey: key2,
            amountToFund: BigInt(100),
            initialBalance: BigInt(50),
            initialCipherBalance: balance2,
            nonce: BigInt(1),
            prefixData: prefixData
        )

        // Different keys produce different proofs
        #expect(result1.proof.Ax != result2.proof.Ax)
        #expect(result1.inputs.y != result2.inputs.y)
    }

    /// Test invalid stored balance detection
    @Test func invalidStoredBalanceDetection() {
        let publicKey = GENERATOR.multiply(Self.TEST_PRIVATE_KEY)

        // Create cipher balance for amount 30, but claim it's 40
        let actualCipherBalance = createCipherBalance(
            y: publicKey,
            amount: BigInt(30),
            random: Self.RANDOM_R
        )

        let prefixData = GeneralPrefixData(
            chainId: Self.CHAIN_ID,
            tongoAddress: Self.TONGO_ADDRESS
        )

        // Should throw because claimed balance doesn't match encrypted balance
        #expect(throws: TongoError.invalidStoredBalance) {
            _ = try proveFund(
                privateKey: Self.TEST_PRIVATE_KEY,
                amountToFund: Self.AMOUNT_TO_FUND,
                initialBalance: BigInt(40),  // Wrong balance!
                initialCipherBalance: actualCipherBalance,
                nonce: Self.TEST_NONCE,
                prefixData: prefixData
            )
        }
    }
}
