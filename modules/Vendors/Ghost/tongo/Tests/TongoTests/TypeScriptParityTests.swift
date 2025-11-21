import Testing
import BigInt
@testable import Tongo
@testable import SHE

/**
 * TypeScript Parity Tests
 * Uses EXACT inputs from TypeScript unit tests to verify 1-to-1 equivalence
 *
 * Reference: typescript-reference/tongo-sdk/test/unit/
 *
 * These tests use identical inputs to TypeScript tests and log outputs
 * for manual cross-verification of proof field values.
 */

struct TypeScriptParityTests {

    // MARK: - Fund Prover Parity

    /// Fund prover with exact TypeScript test inputs
    /// Reference: typescript-reference/tongo-sdk/test/unit/fund.test.ts
    @Test func fundProverTypeScriptParity() throws {
        print("\n=== FUND PROVER - TypeScript Parity Test ===")

        // Exact inputs from TypeScript test
        let privateKey = BigInt(290820943832)
        let initialBalance = BigInt(30)
        let amountToFund = BigInt(100)
        let r = BigInt("31092830921839021")
        let nonce = BigInt(1)
        let chainId = BigInt(1111)
        let tongoAddress = BigInt(22222)

        let publicKey = GENERATOR.multiply(privateKey)
        let initialCipherBalance = createCipherBalance(y: publicKey, amount: initialBalance, random: r)
        let prefixData = GeneralPrefixData(chainId: chainId, tongoAddress: tongoAddress)

        print("Inputs:")
        print("  privateKey: \(privateKey)")
        print("  initialBalance: \(initialBalance)")
        print("  amountToFund: \(amountToFund)")
        print("  r: \(r)")
        print("  nonce: \(nonce)")

        // Generate proof
        let result = try proveFund(
            privateKey: privateKey,
            amountToFund: amountToFund,
            initialBalance: initialBalance,
            initialCipherBalance: initialCipherBalance,
            nonce: nonce,
            prefixData: prefixData
        )

        // Log proof outputs for comparison
        let axAffine = result.proof.Ax.toAffine()
        print("\nProof outputs:")
        print("  Ax.x: \(axAffine.x)")
        print("  Ax.y: \(axAffine.y)")
        print("  sx: \(result.proof.sx)")

        let newBalanceL = result.newBalance.L.toAffine()
        let newBalanceR = result.newBalance.R.toAffine()
        print("\nNew balance:")
        print("  L.x: \(newBalanceL.x)")
        print("  L.y: \(newBalanceL.y)")
        print("  R.x: \(newBalanceR.x)")
        print("  R.y: \(newBalanceR.y)")

        // Verify proof
        let valid = try verifyFund(inputs: result.inputs, proof: result.proof)
        #expect(valid, "Fund proof must verify")

        // Verify new balance correctness
        let expectedBalance = initialBalance + amountToFund
        let decrypted = result.newBalance.L.subtract(result.newBalance.R.multiplyUnsafe(privateKey))
        let expected = GENERATOR.multiplyUnsafe(expectedBalance)
        #expect(decrypted == expected, "New balance must be correct")

        print("\n✓ Fund prover test passed\n")
    }

    // MARK: - Audit Prover Parity

    /// Audit prover with exact TypeScript test inputs
    /// Reference: typescript-reference/tongo-sdk/test/unit/audit.test.ts
    @Test func auditProverTypeScriptParity() throws {
        print("\n=== AUDIT PROVER - TypeScript Parity Test ===")

        // Exact inputs from TypeScript test
        let privateKey = BigInt(290820943832)
        let auditorPrivateKey = BigInt(109283109831)
        let initialBalance = BigInt(300)
        let r = BigInt(89327498324)

        let publicKey = GENERATOR.multiply(privateKey)
        let auditorPublicKey = GENERATOR.multiply(auditorPrivateKey)
        let initialCipherBalance = createCipherBalance(y: publicKey, amount: initialBalance, random: r)

        print("Inputs:")
        print("  privateKey: \(privateKey)")
        print("  auditorPrivateKey: \(auditorPrivateKey)")
        print("  initialBalance: \(initialBalance)")
        print("  r: \(r)")

        // Generate proof
        let result = try proveAudit(
            privateKey: privateKey,
            initialBalance: initialBalance,
            initialCipherBalance: initialCipherBalance,
            auditorPubKey: auditorPublicKey
        )

        // Log proof outputs
        let axAffine = result.proof.Ax.toAffine()
        let al0Affine = result.proof.AL0.toAffine()
        let al1Affine = result.proof.AL1.toAffine()
        let ar1Affine = result.proof.AR1.toAffine()

        print("\nProof outputs:")
        print("  Ax.x: \(axAffine.x)")
        print("  Ax.y: \(axAffine.y)")
        print("  AL0.x: \(al0Affine.x)")
        print("  AL0.y: \(al0Affine.y)")
        print("  AL1.x: \(al1Affine.x)")
        print("  AL1.y: \(al1Affine.y)")
        print("  AR1.x: \(ar1Affine.x)")
        print("  AR1.y: \(ar1Affine.y)")
        print("  sx: \(result.proof.sx)")
        print("  sr: \(result.proof.sr)")
        print("  sb: \(result.proof.sb)")

        // Verify proof
        let valid = try verifyAudit(inputs: result.inputs, proof: result.proof)
        #expect(valid, "Audit proof must verify")

        // Verify auditor can decrypt
        let decryptedAudited = result.inputs.auditedBalance.L.subtract(
            result.inputs.auditedBalance.R.multiplyUnsafe(auditorPrivateKey)
        )
        let expected = GENERATOR.multiplyUnsafe(initialBalance)
        #expect(decryptedAudited == expected, "Audited balance must be correct")

        print("\n✓ Audit prover test passed\n")
    }

    // MARK: - Transfer Prover Parity

    /// Transfer prover with exact TypeScript test inputs
    /// Reference: typescript-reference/tongo-sdk/test/unit/transfer.test.ts
    @Test func transferProverTypeScriptParity() throws {
        print("\n=== TRANSFER PROVER - TypeScript Parity Test ===")

        // Exact inputs from TypeScript test
        let privateKeySender = BigInt(290820943832)
        let privateKeyReceiver = BigInt(91283091283109)
        let initialBalance = BigInt(300)
        let amountToSend = BigInt(100)
        let r = BigInt(7432847328432)
        let nonce = BigInt(1)
        let chainId = BigInt(1111)
        let tongoAddress = BigInt(22222)
        let bitSize = 32

        let publicKeySender = GENERATOR.multiply(privateKeySender)
        let publicKeyReceiver = GENERATOR.multiply(privateKeyReceiver)
        let initialCipherBalance = createCipherBalance(y: publicKeySender, amount: initialBalance, random: r)
        let prefixData = GeneralPrefixData(chainId: chainId, tongoAddress: tongoAddress)

        print("Inputs:")
        print("  privateKeySender: \(privateKeySender)")
        print("  privateKeyReceiver: \(privateKeyReceiver)")
        print("  initialBalance: \(initialBalance)")
        print("  amountToSend: \(amountToSend)")
        print("  r: \(r)")
        print("  nonce: \(nonce)")
        print("  bitSize: \(bitSize)")

        // Generate proof
        let result = try proveTransfer(
            privateKey: privateKeySender,
            to: publicKeyReceiver,
            initialBalance: initialBalance,
            amountToTransfer: amountToSend,
            initialCipherBalance: initialCipherBalance,
            nonce: nonce,
            bitSize: bitSize,
            prefixData: prefixData
        )

        // Log key proof fields
        let axAffine = result.proof.Ax.toAffine()
        print("\nProof outputs (sample):")
        print("  Ax.x: \(axAffine.x)")
        print("  Ax.y: \(axAffine.y)")
        print("  sx: \(result.proof.sx)")
        print("  sr: \(result.proof.sr)")
        print("  sb: \(result.proof.sb)")

        // Verify proof
        let valid = try verifyTransfer(inputs: result.inputs, proof: result.proof)
        #expect(valid, "Transfer proof must verify")

        // Verify balances
        let expectedRemaining = initialBalance - amountToSend
        let decryptedSender = result.newBalance.L.subtract(result.newBalance.R.multiplyUnsafe(privateKeySender))
        let expectedSender = GENERATOR.multiplyUnsafe(expectedRemaining)
        #expect(decryptedSender == expectedSender, "Sender balance must be correct")

        let decryptedReceiver = result.inputs.transferBalance.L.subtract(
            result.inputs.transferBalance.R.multiplyUnsafe(privateKeyReceiver)
        )
        let expectedReceiver = GENERATOR.multiplyUnsafe(amountToSend)
        #expect(decryptedReceiver == expectedReceiver, "Receiver balance must be correct")

        print("\n✓ Transfer prover test passed\n")
    }

    // MARK: - Rollover Prover Parity

    /// Rollover prover with exact TypeScript test inputs
    /// Reference: typescript-reference/tongo-sdk/test/unit/rollover.test.ts
    @Test func rolloverProverTypeScriptParity() throws {
        print("\n=== ROLLOVER PROVER - TypeScript Parity Test ===")

        // Exact inputs from TypeScript test
        let privateKey = BigInt(290820943832)
        let nonce = BigInt(1)
        let chainId = BigInt(1111)
        let tongoAddress = BigInt(22222)

        let prefixData = GeneralPrefixData(chainId: chainId, tongoAddress: tongoAddress)

        print("Inputs:")
        print("  privateKey: \(privateKey)")
        print("  nonce: \(nonce)")

        // Generate proof
        let result = try proveRollover(
            privateKey: privateKey,
            nonce: nonce,
            prefixData: prefixData
        )

        // Log proof outputs
        let axAffine = result.proof.Ax.toAffine()
        print("\nProof outputs:")
        print("  Ax.x: \(axAffine.x)")
        print("  Ax.y: \(axAffine.y)")
        print("  sx: \(result.proof.sx)")

        // Verify proof
        let valid = try verifyRollover(inputs: result.inputs, proof: result.proof)
        #expect(valid, "Rollover proof must verify")

        // Verify public key matches
        let expectedPublicKey = GENERATOR.multiply(privateKey)
        #expect(result.inputs.y == expectedPublicKey, "Public key must match")

        print("\n✓ Rollover prover test passed\n")
    }

    // MARK: - Withdraw Prover Parity

    /// Withdraw prover with exact TypeScript test inputs
    /// Reference: typescript-reference/tongo-sdk/test/unit/withdraw.test.ts
    @Test func withdrawProverTypeScriptParity() throws {
        print("\n=== WITHDRAW PROVER - TypeScript Parity Test ===")

        // Exact inputs from TypeScript test
        let privateKey = BigInt(290820943832)
        let initialBalance = BigInt(300)
        let amountToWithdraw = BigInt(100)
        let sendTo = BigInt(92038923)
        let r = BigInt(89327498324)
        let nonce = BigInt(1)
        let chainId = BigInt(1111)
        let tongoAddress = BigInt(22222)
        let bitSize = 32

        let publicKey = GENERATOR.multiply(privateKey)
        let initialCipherBalance = createCipherBalance(y: publicKey, amount: initialBalance, random: r)
        let prefixData = GeneralPrefixData(chainId: chainId, tongoAddress: tongoAddress)

        print("Inputs:")
        print("  privateKey: \(privateKey)")
        print("  initialBalance: \(initialBalance)")
        print("  amountToWithdraw: \(amountToWithdraw)")
        print("  sendTo: \(sendTo)")
        print("  r: \(r)")
        print("  nonce: \(nonce)")
        print("  bitSize: \(bitSize)")

        // Generate proof
        let result = try proveWithdraw(
            privateKey: privateKey,
            initialBalance: initialBalance,
            amount: amountToWithdraw,
            to: sendTo,
            initialCipherBalance: initialCipherBalance,
            nonce: nonce,
            bitSize: bitSize,
            prefixData: prefixData
        )

        // Log key proof fields
        let axAffine = result.proof.Ax.toAffine()
        print("\nProof outputs (sample):")
        print("  Ax.x: \(axAffine.x)")
        print("  Ax.y: \(axAffine.y)")
        print("  sx: \(result.proof.sx)")
        print("  sr: \(result.proof.sr)")
        print("  sb: \(result.proof.sb)")

        // Verify proof
        let valid = try verifyWithdraw(inputs: result.inputs, proof: result.proof)
        #expect(valid, "Withdraw proof must verify")

        // Verify new balance
        let expectedRemaining = initialBalance - amountToWithdraw
        let decrypted = result.newBalance.L.subtract(result.newBalance.R.multiplyUnsafe(privateKey))
        let expected = GENERATOR.multiplyUnsafe(expectedRemaining)
        #expect(decrypted == expected, "New balance must be correct")

        print("\n✓ Withdraw prover test passed\n")
    }

    // MARK: - Ragequit Prover Parity

    /// Ragequit prover with exact TypeScript test inputs
    /// Reference: typescript-reference/tongo-sdk/test/unit/ragequit.test.ts
    @Test func ragequitProverTypeScriptParity() throws {
        print("\n=== RAGEQUIT PROVER - TypeScript Parity Test ===")

        // Exact inputs from TypeScript test
        let privateKey = BigInt(290820943832)
        let initialBalance = BigInt(300)
        let sendTo = BigInt(92038923)
        let r = BigInt(89327498324)
        let nonce = BigInt(1)
        let chainId = BigInt(1111)
        let tongoAddress = BigInt(22222)

        let publicKey = GENERATOR.multiply(privateKey)
        let initialCipherBalance = createCipherBalance(y: publicKey, amount: initialBalance, random: r)
        let prefixData = GeneralPrefixData(chainId: chainId, tongoAddress: tongoAddress)

        print("Inputs:")
        print("  privateKey: \(privateKey)")
        print("  initialBalance: \(initialBalance)")
        print("  sendTo: \(sendTo)")
        print("  r: \(r)")
        print("  nonce: \(nonce)")

        // Generate proof
        let result = try proveRagequit(
            privateKey: privateKey,
            initialCipherBalance: initialCipherBalance,
            nonce: nonce,
            to: sendTo,
            fullAmount: initialBalance,
            prefixData: prefixData
        )

        // Log proof outputs
        let axAffine = result.proof.Ax.toAffine()
        let arAffine = result.proof.AR.toAffine()

        print("\nProof outputs:")
        print("  Ax.x: \(axAffine.x)")
        print("  Ax.y: \(axAffine.y)")
        print("  AR.x: \(arAffine.x)")
        print("  AR.y: \(arAffine.y)")
        print("  sx: \(result.proof.sx)")

        // Verify proof
        let valid = try verifyRagequit(inputs: result.inputs, proof: result.proof)
        #expect(valid, "Ragequit proof must verify")

        // Verify new balance is zero
        let decrypted = result.newBalance.L.subtract(result.newBalance.R.multiplyUnsafe(privateKey))
        let expectedZero = GENERATOR.multiplyUnsafe(BigInt(0))
        #expect(decrypted == expectedZero, "New balance must be zero")

        print("\n✓ Ragequit prover test passed\n")
    }
}
