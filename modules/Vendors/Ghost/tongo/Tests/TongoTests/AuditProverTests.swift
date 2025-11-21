import Testing
import BigInt
@testable import Tongo
@testable import SHE

/**
 * Audit Prover Tests
 * Validates SameEncryptionUnknownRandom-based audit proofs
 * Reference: typescript-reference/tongo-sdk/test/unit/audit.test.ts
 * Reference: typescript-reference/tongo-sdk/src/provers/audit.ts
 */

struct AuditProverTests {

    // Test values from TypeScript test: audit.test.ts:7-16
    static let TEST_PRIVATE_KEY = BigInt(290820943832)
    static let AUDITOR_PRIVATE_KEY = BigInt(109283109831)
    static let INITIAL_BALANCE = BigInt(300)
    static let RANDOM_R = BigInt(89327498324)

    /// Test InputsAudit creation
    @Test func auditInputsCreation() {
        let y = GENERATOR.multiply(Self.TEST_PRIVATE_KEY)
        let auditorPubKey = GENERATOR.multiply(Self.AUDITOR_PRIVATE_KEY)
        let storedBalance = createCipherBalance(
            y: y,
            amount: Self.INITIAL_BALANCE,
            random: Self.RANDOM_R
        )
        let auditedBalance = createCipherBalance(
            y: auditorPubKey,
            amount: Self.INITIAL_BALANCE,
            random: BigInt(123)
        )

        let inputs = InputsAudit(
            y: y,
            storedBalance: storedBalance,
            auditorPubKey: auditorPubKey,
            auditedBalance: auditedBalance
        )

        #expect(inputs.y == y)
        #expect(inputs.storedBalance == storedBalance)
        #expect(inputs.auditorPubKey == auditorPubKey)
        #expect(inputs.auditedBalance == auditedBalance)
    }

    /// Test ProofOfAudit structure
    @Test func proofOfAuditStructure() {
        let Ax = GENERATOR.multiply(BigInt(123))
        let AL0 = GENERATOR.multiply(BigInt(456))
        let AL1 = GENERATOR.multiply(BigInt(789))
        let AR1 = GENERATOR.multiply(BigInt(101))

        let proof = ProofOfAudit(
            Ax: Ax,
            AL0: AL0,
            AL1: AL1,
            AR1: AR1,
            sx: BigInt(111),
            sr: BigInt(222),
            sb: BigInt(333)
        )

        #expect(proof.Ax == Ax)
        #expect(proof.AL0 == AL0)
        #expect(proof.AL1 == AL1)
        #expect(proof.AR1 == AR1)
        #expect(proof.sx == BigInt(111))
        #expect(proof.sr == BigInt(222))
        #expect(proof.sb == BigInt(333))
    }

    /// Test complete audit proof generation and verification
    /// Reference: audit.test.ts:6-26
    @Test func completeAuditProofFlow() throws {
        let publicKey = GENERATOR.multiply(Self.TEST_PRIVATE_KEY)
        let auditorPublicKey = GENERATOR.multiply(Self.AUDITOR_PRIVATE_KEY)
        let initialCipherBalance = createCipherBalance(
            y: publicKey,
            amount: Self.INITIAL_BALANCE,
            random: Self.RANDOM_R
        )

        // Generate proof
        let result = try proveAudit(
            privateKey: Self.TEST_PRIVATE_KEY,
            initialBalance: Self.INITIAL_BALANCE,
            initialCipherBalance: initialCipherBalance,
            auditorPubKey: auditorPublicKey
        )

        // Verify proof structure
        #expect(result.proof.Ax != GENERATOR)
        #expect(result.proof.AL0 != GENERATOR)
        #expect(result.proof.AL1 != GENERATOR)
        #expect(result.proof.AR1 != GENERATOR)
        #expect(result.proof.sx > 0)
        #expect(result.proof.sr > 0)
        #expect(result.proof.sb > 0)

        // Verify inputs match
        #expect(result.inputs.y == publicKey)
        #expect(result.inputs.storedBalance == initialCipherBalance)
        #expect(result.inputs.auditorPubKey == auditorPublicKey)

        // Audited balance should be encrypted under auditor's key
        #expect(result.inputs.auditedBalance.L != initialCipherBalance.L)
        #expect(result.inputs.auditedBalance.R != initialCipherBalance.R)

        // Verify the proof
        let valid = try verifyAudit(inputs: result.inputs, proof: result.proof)
        #expect(valid == true)
    }

    /// Test audit proof with different balances produces different proofs
    @Test func auditProofDifferentBalances() throws {
        let key = Self.TEST_PRIVATE_KEY
        let publicKey = GENERATOR.multiply(key)
        let auditorPublicKey = GENERATOR.multiply(Self.AUDITOR_PRIVATE_KEY)

        let balance1 = BigInt(100)
        let balance2 = BigInt(200)

        let cipher1 = createCipherBalance(y: publicKey, amount: balance1, random: BigInt(1000))
        let cipher2 = createCipherBalance(y: publicKey, amount: balance2, random: BigInt(2000))

        let result1 = try proveAudit(
            privateKey: key,
            initialBalance: balance1,
            initialCipherBalance: cipher1,
            auditorPubKey: auditorPublicKey
        )

        let result2 = try proveAudit(
            privateKey: key,
            initialBalance: balance2,
            initialCipherBalance: cipher2,
            auditorPubKey: auditorPublicKey
        )

        // Different balances produce different proofs
        #expect(result1.proof.sb != result2.proof.sb)  // sb encodes the balance
        #expect(result1.inputs.auditedBalance != result2.inputs.auditedBalance)
    }

    /// Test audit proof with different auditor keys
    @Test func auditProofDifferentAuditors() throws {
        let key = Self.TEST_PRIVATE_KEY
        let publicKey = GENERATOR.multiply(key)
        let cipher = createCipherBalance(y: publicKey, amount: Self.INITIAL_BALANCE, random: Self.RANDOM_R)

        let auditor1 = GENERATOR.multiply(BigInt(111111))
        let auditor2 = GENERATOR.multiply(BigInt(222222))

        let result1 = try proveAudit(
            privateKey: key,
            initialBalance: Self.INITIAL_BALANCE,
            initialCipherBalance: cipher,
            auditorPubKey: auditor1
        )

        let result2 = try proveAudit(
            privateKey: key,
            initialBalance: Self.INITIAL_BALANCE,
            initialCipherBalance: cipher,
            auditorPubKey: auditor2
        )

        // Different auditors produce different audited balances
        #expect(result1.inputs.auditedBalance != result2.inputs.auditedBalance)
        #expect(result1.inputs.auditorPubKey != result2.inputs.auditorPubKey)
    }

    /// Test invalid stored balance detection
    @Test func invalidStoredBalanceInAudit() {
        let publicKey = GENERATOR.multiply(Self.TEST_PRIVATE_KEY)
        let auditorPublicKey = GENERATOR.multiply(Self.AUDITOR_PRIVATE_KEY)

        // Create cipher balance for amount 300, but claim it's 400
        let actualCipherBalance = createCipherBalance(
            y: publicKey,
            amount: BigInt(300),
            random: Self.RANDOM_R
        )

        // Should throw because claimed balance doesn't match encrypted balance
        #expect(throws: TongoError.invalidStoredBalance) {
            _ = try proveAudit(
                privateKey: Self.TEST_PRIVATE_KEY,
                initialBalance: BigInt(400),  // Wrong balance!
                initialCipherBalance: actualCipherBalance,
                auditorPubKey: auditorPublicKey
            )
        }
    }

    /// Test proof determinism (same inputs produce same proof with same randomness)
    /// Note: In practice, proofs use random nonces, so they differ each time
    @Test func auditProofNonDeterminism() throws {
        let publicKey = GENERATOR.multiply(Self.TEST_PRIVATE_KEY)
        let auditorPublicKey = GENERATOR.multiply(Self.AUDITOR_PRIVATE_KEY)
        let cipher = createCipherBalance(y: publicKey, amount: Self.INITIAL_BALANCE, random: Self.RANDOM_R)

        let result1 = try proveAudit(
            privateKey: Self.TEST_PRIVATE_KEY,
            initialBalance: Self.INITIAL_BALANCE,
            initialCipherBalance: cipher,
            auditorPubKey: auditorPublicKey
        )

        let result2 = try proveAudit(
            privateKey: Self.TEST_PRIVATE_KEY,
            initialBalance: Self.INITIAL_BALANCE,
            initialCipherBalance: cipher,
            auditorPubKey: auditorPublicKey
        )

        // Due to random nonces, proofs should be different
        // But both should verify
        let valid1 = try verifyAudit(inputs: result1.inputs, proof: result1.proof)
        let valid2 = try verifyAudit(inputs: result2.inputs, proof: result2.proof)

        #expect(valid1 == true)
        #expect(valid2 == true)

        // The commitments should be different (random nonces)
        #expect(result1.proof.Ax != result2.proof.Ax || result1.proof.AL0 != result2.proof.AL0)
    }
}
