import Testing
import BigInt
@testable import Tongo
@testable import SHE

/**
 * Operations Tests
 * Validates operation data structures
 * Reference: typescript-reference/tongo-sdk/src/operations/
 */

struct OperationsTests {

    // MARK: - Operation Type Tests

    /// Test operation type enum values
    @Test func operationTypeRawValues() {
        #expect(OperationType.audit.rawValue == "audit")
        #expect(OperationType.fund.rawValue == "fund")
        #expect(OperationType.ragequit.rawValue == "ragequit")
        #expect(OperationType.withdraw.rawValue == "withdraw")
        #expect(OperationType.rollover.rawValue == "rollover")
        #expect(OperationType.transfer.rawValue == "transfer")
    }

    // MARK: - Audit Tests

    /// Test Audit structure creation
    @Test func auditCreation() throws {
        let balance = CipherBalance(
            L: GENERATOR.multiply(BigInt(100)),
            R: GENERATOR.multiply(BigInt(200))
        )
        let hint = AEBalance(ciphertext: BigInt(1), nonce: BigInt(2))
        let proof = ProofOfAudit(
            Ax: GENERATOR,
            AL0: GENERATOR.multiply(BigInt(2)),
            AL1: GENERATOR.multiply(BigInt(3)),
            AR1: GENERATOR.multiply(BigInt(4)),
            sx: BigInt(1),
            sr: BigInt(2),
            sb: BigInt(3)
        )

        let audit = Audit(auditedBalance: balance, hint: hint, proof: proof)

        #expect(audit.auditedBalance == balance)
        #expect(audit.hint == hint)
        #expect(audit.proof == proof)
    }

    /// Test ExPost structure creation
    @Test func exPostCreation() {
        let y = GENERATOR.multiply(BigInt(100))
        let storedBalance = CipherBalance(
            L: GENERATOR.multiply(BigInt(10)),
            R: GENERATOR.multiply(BigInt(20))
        )
        let auditorPubKey = GENERATOR.multiply(BigInt(200))
        let auditedBalance = CipherBalance(
            L: GENERATOR.multiply(BigInt(30)),
            R: GENERATOR.multiply(BigInt(40))
        )

        let inputs = InputsAudit(
            y: y,
            storedBalance: storedBalance,
            auditorPubKey: auditorPubKey,
            auditedBalance: auditedBalance
        )
        let proof = ProofOfAudit(
            Ax: GENERATOR,
            AL0: GENERATOR.multiply(BigInt(2)),
            AL1: GENERATOR.multiply(BigInt(3)),
            AR1: GENERATOR.multiply(BigInt(4)),
            sx: BigInt(1),
            sr: BigInt(2),
            sb: BigInt(3)
        )

        let exPost = ExPost(inputs: inputs, proof: proof)

        #expect(exPost.inputs == inputs)
        #expect(exPost.proof == proof)
    }

    // MARK: - Fund Operation Tests

    /// Test FundOperation creation
    @Test func fundOperationCreation() throws {
        let to = GENERATOR.multiply(BigInt(100))
        let amount = BigInt(1000)
        let hint = AEBalance(ciphertext: BigInt(1), nonce: BigInt(2))
        let proof = ProofOfFund(Ax: GENERATOR, sx: BigInt(123))

        let op = FundOperation(
            to: to,
            amount: amount,
            hint: hint,
            proof: proof,
            auditPart: nil
        )

        #expect(op.to == to)
        #expect(op.amount == amount)
        #expect(op.hint == hint)
        #expect(op.auditPart == nil)
    }

    /// Test FundOperation with audit
    @Test func fundOperationWithAudit() throws {
        let to = GENERATOR.multiply(BigInt(100))
        let balance = CipherBalance(
            L: GENERATOR.multiply(BigInt(100)),
            R: GENERATOR.multiply(BigInt(200))
        )
        let audit = Audit(
            auditedBalance: balance,
            hint: AEBalance(ciphertext: BigInt(1), nonce: BigInt(2)),
            proof: ProofOfAudit(
                Ax: GENERATOR,
                AL0: GENERATOR.multiply(BigInt(2)),
                AL1: GENERATOR.multiply(BigInt(3)),
                AR1: GENERATOR.multiply(BigInt(4)),
                sx: BigInt(1),
                sr: BigInt(2),
                sb: BigInt(3)
            )
        )

        let op = FundOperation(
            to: to,
            amount: BigInt(1000),
            hint: AEBalance(ciphertext: BigInt(3), nonce: BigInt(4)),
            proof: ProofOfFund(Ax: GENERATOR, sx: BigInt(123)),
            auditPart: audit
        )

        #expect(op.auditPart != nil)
        #expect(op.auditPart?.auditedBalance == balance)
    }

    // MARK: - Withdraw Operation Tests

    /// Test WithdrawOperation creation
    @Test func withdrawOperationCreation() {
        let from = GENERATOR.multiply(BigInt(100))
        let to = BigInt("123abc", radix: 16)!
        let amount = BigInt(500)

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

        let op = WithdrawOperation(
            from: from,
            to: to,
            amount: amount,
            hint: AEBalance(ciphertext: BigInt(1), nonce: BigInt(2)),
            proof: proof,
            auditPart: nil
        )

        #expect(op.type == .withdraw)
        #expect(op.from == from)
        #expect(op.to == to)
        #expect(op.amount == amount)
    }

    // MARK: - Transfer Operation Tests

    /// Test TransferOperation creation
    @Test func transferOperationCreation() {
        let from = GENERATOR.multiply(BigInt(100))
        let to = GENERATOR.multiply(BigInt(200))
        let transferBalance = CipherBalance(
            L: GENERATOR.multiply(BigInt(10)),
            R: GENERATOR.multiply(BigInt(20))
        )
        let transferBalanceSelf = CipherBalance(
            L: GENERATOR.multiply(BigInt(30)),
            R: GENERATOR.multiply(BigInt(40))
        )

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

        let op = TransferOperation(
            from: from,
            to: to,
            transferBalance: transferBalance,
            transferBalanceSelf: transferBalanceSelf,
            hintTransfer: AEBalance(ciphertext: BigInt(1), nonce: BigInt(2)),
            hintLeftover: AEBalance(ciphertext: BigInt(3), nonce: BigInt(4)),
            proof: proof,
            auditPart: nil,
            auditPartTransfer: nil
        )

        #expect(op.type == .transfer)
        #expect(op.from == from)
        #expect(op.to == to)
        #expect(op.transferBalance == transferBalance)
        #expect(op.transferBalanceSelf == transferBalanceSelf)
    }

    // MARK: - Rollover Operation Tests

    /// Test RolloverOperation creation
    @Test func rolloverOperationCreation() {
        let to = GENERATOR.multiply(BigInt(100))

        let op = RolloverOperation(
            to: to,
            hint: AEBalance(ciphertext: BigInt(1), nonce: BigInt(2)),
            proof: ProofOfRollover(Ax: GENERATOR, sx: BigInt(123))
        )

        #expect(op.type == .rollover)
        #expect(op.to == to)
    }

    // MARK: - Ragequit Operation Tests

    /// Test RagequitOperation creation
    @Test func ragequitOperationCreation() {
        let from = GENERATOR.multiply(BigInt(100))
        let to = BigInt("deadbeef", radix: 16)!
        let amount = BigInt(10000)

        let proof = ProofOfRagequit(
            Ax: GENERATOR,
            AR: GENERATOR.multiply(BigInt(2)),
            sx: BigInt(100)
        )

        let op = RagequitOperation(
            from: from,
            to: to,
            amount: amount,
            hint: AEBalance(ciphertext: BigInt(1), nonce: BigInt(2)),
            proof: proof,
            auditPart: nil
        )

        #expect(op.type == .ragequit)
        #expect(op.from == from)
        #expect(op.to == to)
        #expect(op.amount == amount)
    }

    // MARK: - Equality Tests

    /// Test FundOperation equality
    @Test func fundOperationEquality() {
        let to = GENERATOR.multiply(BigInt(100))
        let hint = AEBalance(ciphertext: BigInt(1), nonce: BigInt(2))

        let op1 = FundOperation(
            to: to,
            amount: BigInt(1000),
            hint: hint,
            proof: ProofOfFund(Ax: GENERATOR, sx: BigInt(123)),
            auditPart: nil
        )
        let op2 = FundOperation(
            to: to,
            amount: BigInt(1000),
            hint: hint,
            proof: ProofOfFund(Ax: GENERATOR, sx: BigInt(123)),
            auditPart: nil
        )

        #expect(op1 == op2)
    }

    /// Test WithdrawOperation inequality for different amounts
    @Test func withdrawOperationInequality() {
        let from = GENERATOR.multiply(BigInt(100))
        let to = BigInt(123)
        let hint = AEBalance(ciphertext: BigInt(1), nonce: BigInt(2))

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

        let op1 = WithdrawOperation(
            from: from,
            to: to,
            amount: BigInt(500),
            hint: hint,
            proof: proof,
            auditPart: nil
        )
        let op2 = WithdrawOperation(
            from: from,
            to: to,
            amount: BigInt(600),  // Different amount
            hint: hint,
            proof: proof,
            auditPart: nil
        )

        #expect(op1 != op2)
    }
}
