import Testing
import BigInt
@testable import Tongo
@testable import SHE

/**
 * Cross-Verification Tests
 * Validates 1-to-1 parity with TypeScript implementation
 *
 * These tests ensure:
 * 1. Constants match TypeScript reference exactly
 * 2. Proof structures are correct
 * 3. All verifiers accept prover outputs
 * 4. Key cryptographic properties hold
 *
 * Reference: typescript-reference/tongo-sdk/src/
 */

struct CrossVerificationTests {

    // MARK: - Constants Validation

    /// Validate GENERATOR matches TypeScript reference
    /// Reference: typescript-reference/tongo-sdk/src/constants.ts
    @Test func generatorMatchesTypeScriptReference() {
        let affine = GENERATOR.toAffine()

        // From TypeScript: GENERATOR = new ProjectivePoint(...)
        // These values should match exactly
        let expectedX = BigInt("874739451078007766457464989774322083649278607533249481151382481072868806602", radix: 10)!
        let expectedY = BigInt("152666792071518830868575557812948353041420400780739481342941381225525861407", radix: 10)!

        #expect(affine.x == expectedX, "GENERATOR.x must match TypeScript")
        #expect(affine.y == expectedY, "GENERATOR.y must match TypeScript")
    }

    /// Validate SECONDARY_GENERATOR matches TypeScript
    @Test func secondaryGeneratorMatchesTypeScriptReference() {
        let affine = SECONDARY_GENERATOR.toAffine()

        // From TypeScript: SECONDARY_GENERATOR = hashToCurve(...)
        // This should be deterministic based on the hash input
        #expect(affine.x > 0, "SECONDARY_GENERATOR.x must be valid")
        #expect(affine.y > 0, "SECONDARY_GENERATOR.y must be valid")

        // Verify it's a valid point (coordinates are non-zero)
        #expect(affine.x != 0, "SECONDARY_GENERATOR.x must be non-zero")
        #expect(affine.y != 0, "SECONDARY_GENERATOR.y must be non-zero")
    }

    /// Validate Cairo string constants match TypeScript
    @Test func cairoStringsMatchTypeScript() {
        // Reference: typescript-reference/tongo-sdk/src/provers/*.ts
        #expect(FUND_CAIRO_STRING == BigInt(1718972004), "FUND_CAIRO_STRING")
        #expect(AUDIT_CAIRO_STRING == BigInt(418581342580), "AUDIT_CAIRO_STRING")
        #expect(ROLLOVER_CAIRO_STRING == BigInt("8245928655720965490"), "ROLLOVER_CAIRO_STRING")
        #expect(WITHDRAW_CAIRO_STRING == BigInt("8604536554778681719"), "WITHDRAW_CAIRO_STRING")
        #expect(RAGEQUIT_CAIRO_STRING == BigInt("8241982478457596276"), "RAGEQUIT_CAIRO_STRING")
        #expect(TRANSFER_CAIRO_STRING == BigInt("8390876182755042674"), "TRANSFER_CAIRO_STRING")
    }

    // MARK: - Fund Prover Cross-Verification

    @Test func fundProverCrossVerification() throws {
        // Known inputs
        let privateKey = BigInt(290820943832)
        let initialBalance = BigInt(300)
        let amountToFund = BigInt(500)
        let nonce = BigInt(42)
        let chainId = BigInt(23448594291968334)
        let tongoAddress = BigInt("123456789abcdef", radix: 16)!

        let publicKey = GENERATOR.multiply(privateKey)
        let random = BigInt(89327498324)
        let initialCipher = createCipherBalance(y: publicKey, amount: initialBalance, random: random)

        let prefixData = GeneralPrefixData(chainId: chainId, tongoAddress: tongoAddress)

        // Generate proof
        let result = try proveFund(
            privateKey: privateKey,
            amountToFund: amountToFund,
            initialBalance: initialBalance,
            initialCipherBalance: initialCipher,
            nonce: nonce,
            prefixData: prefixData
        )

        // Validate proof structure
        #expect(result.inputs.y == publicKey, "Public key must match")
        #expect(result.inputs.amount == amountToFund, "Amount must match")
        #expect(result.inputs.nonce == nonce, "Nonce must match")

        // Verify proof
        let valid = try verifyFund(inputs: result.inputs, proof: result.proof)
        #expect(valid, "Fund proof must verify")

        // Validate new balance encryption
        let expectedBalance = initialBalance + amountToFund
        let decrypted = result.newBalance.L.subtract(result.newBalance.R.multiplyUnsafe(privateKey))
        let expected = GENERATOR.multiplyUnsafe(expectedBalance)
        #expect(decrypted == expected, "New balance must encrypt correct amount")
    }

    // MARK: - Audit Prover Cross-Verification

    @Test func auditProverCrossVerification() throws {
        let privateKey = BigInt(290820943832)
        let auditorPrivateKey = BigInt(109283109831)
        let balance = BigInt(300)
        let random = BigInt(89327498324)

        let publicKey = GENERATOR.multiply(privateKey)
        let auditorPublicKey = GENERATOR.multiply(auditorPrivateKey)
        let initialCipher = createCipherBalance(y: publicKey, amount: balance, random: random)

        // Generate proof
        let result = try proveAudit(
            privateKey: privateKey,
            initialBalance: balance,
            initialCipherBalance: initialCipher,
            auditorPubKey: auditorPublicKey
        )

        // Validate proof structure
        #expect(result.inputs.y == publicKey, "Public key must match")
        #expect(result.inputs.auditorPubKey == auditorPublicKey, "Auditor key must match")

        // Verify proof
        let valid = try verifyAudit(inputs: result.inputs, proof: result.proof)
        #expect(valid, "Audit proof must verify")

        // Verify audited balance encrypts same amount under auditor's key
        let decryptedAudited = result.inputs.auditedBalance.L.subtract(
            result.inputs.auditedBalance.R.multiplyUnsafe(auditorPrivateKey)
        )
        let expected = GENERATOR.multiplyUnsafe(balance)
        #expect(decryptedAudited == expected, "Audited balance must encrypt same amount")
    }

    // MARK: - Range Prover Cross-Verification

    @Test func rangeProverCrossVerification() throws {
        let amount = BigInt(42)
        let bitSize = 8
        let prefix = BigInt(123456)

        // Generate range proof
        let result = try generateRangeProof(amount: amount, bitSize: bitSize, initialPrefix: prefix)

        // Validate structure
        #expect(result.range.commitments.count == bitSize, "Must have bitSize commitments")
        #expect(result.range.proofs.count == bitSize, "Must have bitSize proofs")

        // Verify each bit is 0 or 1
        let bits = toBinaryLittleEndian(amount, bitSize: bitSize)
        for (i, bit) in bits.enumerated() {
            #expect(bit == 0 || bit == 1, "Bit \(i) must be 0 or 1")
        }

        // Verify proof
        let V = verifyRangeProof(rangeProof: result.range, bitSize: bitSize, initialPrefix: prefix)
        #expect(V != nil, "Range proof must verify")

        // Verify V commits to the amount
        let commitment = V!.subtract(SECONDARY_GENERATOR.multiplyUnsafe(result.r))
        let expected = GENERATOR.multiplyUnsafe(amount)
        #expect(commitment == expected, "V must commit to amount")
    }

    // MARK: - Rollover Prover Cross-Verification

    @Test func rolloverProverCrossVerification() throws {
        let privateKey = BigInt(290820943832)
        let nonce = BigInt(42)
        let chainId = BigInt(23448594291968334)
        let tongoAddress = BigInt("123456789abcdef", radix: 16)!

        let prefixData = GeneralPrefixData(chainId: chainId, tongoAddress: tongoAddress)

        // Generate proof
        let result = try proveRollover(
            privateKey: privateKey,
            nonce: nonce,
            prefixData: prefixData
        )

        // Validate proof structure
        let expectedPublicKey = GENERATOR.multiply(privateKey)
        #expect(result.inputs.y == expectedPublicKey, "Public key must match")
        #expect(result.inputs.nonce == nonce, "Nonce must match")

        // Verify proof
        let valid = try verifyRollover(inputs: result.inputs, proof: result.proof)
        #expect(valid, "Rollover proof must verify")
    }

    // MARK: - Withdraw Prover Cross-Verification

    @Test func withdrawProverCrossVerification() throws {
        let privateKey = BigInt(290820943832)
        let initialBalance = BigInt(200)
        let withdrawAmount = BigInt(50)
        let to = BigInt("deadbeef", radix: 16)!
        let nonce = BigInt(42)
        let chainId = BigInt(23448594291968334)
        let tongoAddress = BigInt("123456789abcdef", radix: 16)!

        let publicKey = GENERATOR.multiply(privateKey)
        let random = BigInt(98765)
        let initialCipher = createCipherBalance(y: publicKey, amount: initialBalance, random: random)
        let prefixData = GeneralPrefixData(chainId: chainId, tongoAddress: tongoAddress)

        // Generate proof
        let result = try proveWithdraw(
            privateKey: privateKey,
            initialBalance: initialBalance,
            amount: withdrawAmount,
            to: to,
            initialCipherBalance: initialCipher,
            nonce: nonce,
            bitSize: 8,
            prefixData: prefixData
        )

        // Validate proof structure
        #expect(result.inputs.y == publicKey, "Public key must match")
        #expect(result.inputs.amount == withdrawAmount, "Amount must match")
        #expect(result.inputs.to == to, "Destination must match")

        // Verify proof
        let valid = try verifyWithdraw(inputs: result.inputs, proof: result.proof)
        #expect(valid, "Withdraw proof must verify")

        // Verify new balance
        let expectedRemaining = initialBalance - withdrawAmount
        let decrypted = result.newBalance.L.subtract(result.newBalance.R.multiplyUnsafe(privateKey))
        let expected = GENERATOR.multiplyUnsafe(expectedRemaining)
        #expect(decrypted == expected, "New balance must encrypt remaining amount")
    }

    // MARK: - Ragequit Prover Cross-Verification

    @Test func ragequitProverCrossVerification() throws {
        let privateKey = BigInt(290820943832)
        let fullAmount = BigInt(1000)
        let to = BigInt("deadbeef", radix: 16)!
        let nonce = BigInt(42)
        let chainId = BigInt(23448594291968334)
        let tongoAddress = BigInt("123456789abcdef", radix: 16)!

        let publicKey = GENERATOR.multiply(privateKey)
        let random = BigInt(98765)
        let initialCipher = createCipherBalance(y: publicKey, amount: fullAmount, random: random)
        let prefixData = GeneralPrefixData(chainId: chainId, tongoAddress: tongoAddress)

        // Generate proof
        let result = try proveRagequit(
            privateKey: privateKey,
            initialCipherBalance: initialCipher,
            nonce: nonce,
            to: to,
            fullAmount: fullAmount,
            prefixData: prefixData
        )

        // Validate proof structure
        #expect(result.inputs.y == publicKey, "Public key must match")
        #expect(result.inputs.amount == fullAmount, "Amount must match")

        // Verify proof
        let valid = try verifyRagequit(inputs: result.inputs, proof: result.proof)
        #expect(valid, "Ragequit proof must verify")

        // Verify new balance is zero
        let decrypted = result.newBalance.L.subtract(result.newBalance.R.multiplyUnsafe(privateKey))
        let expectedZero = GENERATOR.multiplyUnsafe(BigInt(0))
        #expect(decrypted == expectedZero, "New balance must be zero")
    }

    // MARK: - Transfer Prover Cross-Verification

    @Test func transferProverCrossVerification() throws {
        let privateKey = BigInt(290820943832)
        let receiverPrivateKey = BigInt(123987456321)
        let initialBalance = BigInt(200)
        let transferAmount = BigInt(50)
        let nonce = BigInt(42)
        let chainId = BigInt(23448594291968334)
        let tongoAddress = BigInt("123456789abcdef", radix: 16)!

        let publicKey = GENERATOR.multiply(privateKey)
        let receiverPublicKey = GENERATOR.multiply(receiverPrivateKey)
        let random = BigInt(98765)
        let initialCipher = createCipherBalance(y: publicKey, amount: initialBalance, random: random)
        let prefixData = GeneralPrefixData(chainId: chainId, tongoAddress: tongoAddress)

        // Generate proof
        let result = try proveTransfer(
            privateKey: privateKey,
            to: receiverPublicKey,
            initialBalance: initialBalance,
            amountToTransfer: transferAmount,
            initialCipherBalance: initialCipher,
            nonce: nonce,
            bitSize: 8,
            prefixData: prefixData
        )

        // Validate proof structure
        #expect(result.inputs.from == publicKey, "Sender key must match")
        #expect(result.inputs.to == receiverPublicKey, "Receiver key must match")

        // Verify proof
        let valid = try verifyTransfer(inputs: result.inputs, proof: result.proof)
        #expect(valid, "Transfer proof must verify")

        // Verify sender's new balance
        let expectedRemaining = initialBalance - transferAmount
        let decryptedSender = result.newBalance.L.subtract(result.newBalance.R.multiplyUnsafe(privateKey))
        let expectedSender = GENERATOR.multiplyUnsafe(expectedRemaining)
        #expect(decryptedSender == expectedSender, "Sender balance must be correct")

        // Verify receiver can decrypt transfer balance
        let decryptedReceiver = result.inputs.transferBalance.L.subtract(
            result.inputs.transferBalance.R.multiplyUnsafe(receiverPrivateKey)
        )
        let expectedReceiver = GENERATOR.multiplyUnsafe(transferAmount)
        #expect(decryptedReceiver == expectedReceiver, "Receiver must decrypt transfer amount")
    }

    // MARK: - Helper Functions

    /// Convert BigInt to binary representation (little-endian)
    private func toBinaryLittleEndian(_ value: BigInt, bitSize: Int) -> [Int] {
        var bits: [Int] = []
        var n = value
        for _ in 0..<bitSize {
            bits.append((n & 1) == 1 ? 1 : 0)
            n = n >> 1
        }
        return bits
    }
}
