import Testing
import Foundation
import BigInt
@testable import Tongo
@testable import WalletSDK

/// Tests for Operation API equivalence between TypeScript and Swift
/// These tests verify that the high-level Operation structures match exactly
/// Reference: typescript-reference/tongo-sdk/src/operations/
struct OperationEquivalenceTests {

  // MARK: - FundOperation Tests

  /// Test FundOperation structure and serialization
  @Test func fundOperationStructure() throws {
    // Create test data
    let privateKey = BigInt(12345)
    let publicKey = GENERATOR.multiply(privateKey)
    let initialBalance = BigInt(50)
    let amountToFund = BigInt(100)
    let _r = BigInt(98765)
    let initialCipherBalance = createCipherBalance(y: publicKey, amount: initialBalance, random: _r)
    let nonce = BigInt(1)
    let prefixData = GeneralPrefixData(chainId: BigInt(1111), tongoAddress: BigInt(22222))

    // Prove fund operation
    let fundResult = try proveFund(
      privateKey: privateKey,
      amountToFund: amountToFund,
      initialBalance: initialBalance,
      initialCipherBalance: initialCipherBalance,
      nonce: nonce,
      prefixData: prefixData
    )

    // Create hint (simplified - real version would use ECDH + HKDF)
    let hint = AEBalance(ciphertext: BigInt(999), nonce: nonce + 1)

    // Create operation
    let operation = FundOperation(
      to: publicKey,
      amount: amountToFund,
      hint: hint,
      proof: fundResult.proof,
      auditPart: nil
    )

    // Test structure
    #expect(operation.type == .fund)
    #expect(operation.to == publicKey)
    #expect(operation.amount == amountToFund)
    #expect(operation.hint == hint)
    #expect(operation.proof.Ax == fundResult.proof.Ax)
    #expect(operation.proof.sx == fundResult.proof.sx)
    #expect(operation.auditPart == nil)

    // Test serialization
    let serialized = operation.toSerializable()
    #expect(serialized["amount"] as? String == amountToFund.description)

    let toDict = serialized["to"] as? [String: String]
    #expect(toDict != nil)

    let hintDict = serialized["hint"] as? [String: String]
    #expect(hintDict != nil)
    #expect(hintDict?["ciphertext"] == hint.ciphertext.description)
    #expect(hintDict?["nonce"] == hint.nonce.description)
  }

  /// Test FundOperation with audit
  @Test func fundOperationWithAudit() throws {
    let privateKey = BigInt(54321)
    let publicKey = GENERATOR.multiply(privateKey)
    let initialBalance = BigInt(200)
    let amountToFund = BigInt(50)
    let _r = BigInt(11111)
    let initialCipherBalance = createCipherBalance(y: publicKey, amount: initialBalance, random: _r)
    let nonce = BigInt(5)
    let prefixData = GeneralPrefixData(chainId: BigInt(2222), tongoAddress: BigInt(33333))

    let fundResult = try proveFund(
      privateKey: privateKey,
      amountToFund: amountToFund,
      initialBalance: initialBalance,
      initialCipherBalance: initialCipherBalance,
      nonce: nonce,
      prefixData: prefixData
    )

    let hint = AEBalance(ciphertext: BigInt(888), nonce: nonce + 1)

    // Create audit (simplified)
    let auditBalance = BigInt(250)
    let auditR = BigInt(77777)
    let auditCipherBalance = createCipherBalance(y: publicKey, amount: auditBalance, random: auditR)
    let auditorPubKey = GENERATOR.multiply(BigInt(99999))
    let auditResult = try proveAudit(
      privateKey: privateKey,
      initialBalance: auditBalance,
      initialCipherBalance: auditCipherBalance,
      auditorPubKey: auditorPubKey
    )
    let auditHint = AEBalance(ciphertext: BigInt(777), nonce: nonce + 1)
    let audit = Audit(
      auditedBalance: auditCipherBalance,
      hint: auditHint,
      proof: auditResult.proof
    )

    let operation = FundOperation(
      to: publicKey,
      amount: amountToFund,
      hint: hint,
      proof: fundResult.proof,
      auditPart: audit
    )

    // Test audit is included
    #expect(operation.auditPart != nil)
    #expect(operation.auditPart?.auditedBalance == auditCipherBalance)
    #expect(operation.auditPart?.hint == auditHint)

    // Test serialization includes audit
    let serialized = operation.toSerializable()
    let auditDict = serialized["auditPart"] as? [String: Any]
    #expect(auditDict != nil)
  }

  // MARK: - TransferOperation Tests

  /// Test TransferOperation structure
  @Test func transferOperationStructure() throws {
    let privateKeySender = BigInt(11111)
    let publicKeySender = GENERATOR.multiply(privateKeySender)
    let privateKeyReceiver = BigInt(22222)
    let publicKeyReceiver = GENERATOR.multiply(privateKeyReceiver)

    let initialBalance = BigInt(500)
    let transferAmount = BigInt(150)
    let _r = BigInt(99999)
    let initialCipherBalance = createCipherBalance(y: publicKeySender, amount: initialBalance, random: _r)
    let nonce = BigInt(3)
    let bitSize = 32
    let prefixData = GeneralPrefixData(chainId: BigInt(1), tongoAddress: BigInt(2))

    let transferResult = try proveTransfer(
      privateKey: privateKeySender,
      to: publicKeyReceiver,
      initialBalance: initialBalance,
      amountToTransfer: transferAmount,
      initialCipherBalance: initialCipherBalance,
      nonce: nonce,
      bitSize: bitSize,
      prefixData: prefixData
    )

    let hintTransfer = AEBalance(ciphertext: BigInt(111), nonce: nonce + 1)
    let hintLeftover = AEBalance(ciphertext: BigInt(222), nonce: nonce + 1)

    let operation = TransferOperation(
      from: publicKeySender,
      to: publicKeyReceiver,
      transferBalance: transferResult.inputs.transferBalance,
      transferBalanceSelf: transferResult.inputs.transferBalanceSelf,
      hintTransfer: hintTransfer,
      hintLeftover: hintLeftover,
      proof: transferResult.proof,
      auditPart: nil,
      auditPartTransfer: nil
    )

    // Test structure
    #expect(operation.type == .transfer)
    #expect(operation.from == publicKeySender)
    #expect(operation.to == publicKeyReceiver)
    #expect(operation.transferBalance == transferResult.inputs.transferBalance)
    #expect(operation.transferBalanceSelf == transferResult.inputs.transferBalanceSelf)
    #expect(operation.hintTransfer == hintTransfer)
    #expect(operation.hintLeftover == hintLeftover)

    // Test serialization
    let serialized = operation.toSerializable()
    #expect(serialized["from"] != nil)
    #expect(serialized["to"] != nil)
    #expect(serialized["transferBalance"] != nil)
    #expect(serialized["transferBalanceSelf"] != nil)
    #expect(serialized["hintTransfer"] != nil)
    #expect(serialized["hintLeftover"] != nil)
  }

  // MARK: - RolloverOperation Tests

  /// Test RolloverOperation structure
  @Test func rolloverOperationStructure() throws {
    let privateKey = BigInt(33333)
    let publicKey = GENERATOR.multiply(privateKey)
    let nonce = BigInt(7)
    let prefixData = GeneralPrefixData(chainId: BigInt(111), tongoAddress: BigInt(222))

    let rolloverResult = try proveRollover(
      privateKey: privateKey,
      nonce: nonce,
      prefixData: prefixData
    )

    let hint = AEBalance(ciphertext: BigInt(555), nonce: nonce + 1)

    let operation = RolloverOperation(
      to: publicKey,
      hint: hint,
      proof: rolloverResult.proof
    )

    // Test structure
    #expect(operation.type == .rollover)
    #expect(operation.to == publicKey)
    #expect(operation.hint == hint)
    #expect(operation.proof == rolloverResult.proof)

    // Test serialization
    let serialized = operation.toSerializable()
    #expect(serialized["to"] != nil)
    #expect(serialized["hint"] != nil)
    #expect(serialized["proof"] != nil)
  }

  // MARK: - WithdrawOperation Tests

  /// Test WithdrawOperation structure
  @Test func withdrawOperationStructure() throws {
    let privateKey = BigInt(44444)
    let publicKey = GENERATOR.multiply(privateKey)
    let initialBalance = BigInt(1000)
    let withdrawAmount = BigInt(300)
    let toAddress = BigInt("1234567890abcdef", radix: 16)!
    let _r = BigInt(88888)
    let initialCipherBalance = createCipherBalance(y: publicKey, amount: initialBalance, random: _r)
    let nonce = BigInt(9)
    let bitSize = 32
    let prefixData = GeneralPrefixData(chainId: BigInt(1), tongoAddress: BigInt(2))

    let withdrawResult = try proveWithdraw(
      privateKey: privateKey,
      initialBalance: initialBalance,
      amount: withdrawAmount,
      to: toAddress,
      initialCipherBalance: initialCipherBalance,
      nonce: nonce,
      bitSize: bitSize,
      prefixData: prefixData
    )

    let hint = AEBalance(ciphertext: BigInt(666), nonce: nonce + 1)

    let operation = WithdrawOperation(
      from: publicKey,
      to: toAddress,
      amount: withdrawAmount,
      hint: hint,
      proof: withdrawResult.proof,
      auditPart: nil
    )

    // Test structure
    #expect(operation.type == .withdraw)
    #expect(operation.from == publicKey)
    #expect(operation.to == toAddress)
    #expect(operation.amount == withdrawAmount)
    #expect(operation.hint == hint)

    // Test serialization
    let serialized = operation.toSerializable()
    #expect(serialized["from"] != nil)
    #expect(serialized["to"] as? String == "0x" + String(toAddress, radix: 16))
    #expect(serialized["amount"] as? String == withdrawAmount.description)
  }

  // MARK: - RagequitOperation Tests

  /// Test RagequitOperation structure
  @Test func ragequitOperationStructure() throws {
    let privateKey = BigInt(55555)
    let publicKey = GENERATOR.multiply(privateKey)
    let currentBalance = BigInt(1500)
    let toAddress = BigInt("fedcba0987654321", radix: 16)!
    let _r = BigInt(66666)
    let currentCipherBalance = createCipherBalance(y: publicKey, amount: currentBalance, random: _r)
    let nonce = BigInt(11)
    let prefixData = GeneralPrefixData(chainId: BigInt(1), tongoAddress: BigInt(2))

    let ragequitResult = try proveRagequit(
      privateKey: privateKey,
      initialCipherBalance: currentCipherBalance,
      nonce: nonce,
      to: toAddress,
      fullAmount: currentBalance,
      prefixData: prefixData
    )

    let hint = AEBalance(ciphertext: BigInt(0), nonce: nonce + 1)

    let operation = RagequitOperation(
      from: publicKey,
      to: toAddress,
      amount: currentBalance,
      hint: hint,
      proof: ragequitResult.proof,
      auditPart: nil
    )

    // Test structure
    #expect(operation.type == .ragequit)
    #expect(operation.from == publicKey)
    #expect(operation.to == toAddress)
    #expect(operation.amount == currentBalance)
    #expect(operation.hint == hint)

    // Test serialization
    let serialized = operation.toSerializable()
    #expect(serialized["from"] != nil)
    #expect(serialized["to"] as? String == "0x" + String(toAddress, radix: 16))
    #expect(serialized["amount"] as? String == currentBalance.description)
  }

  // MARK: - Equatable Tests

  /// Test FundOperation equality
  @Test func fundOperationEquality() throws {
    let publicKey = GENERATOR.multiply(BigInt(123))
    let amount = BigInt(100)
    let hint = AEBalance(ciphertext: BigInt(999), nonce: BigInt(1))
    let proof = ProofOfFund(Ax: GENERATOR, sx: BigInt(456))

    let op1 = FundOperation(to: publicKey, amount: amount, hint: hint, proof: proof, auditPart: nil)
    let op2 = FundOperation(to: publicKey, amount: amount, hint: hint, proof: proof, auditPart: nil)
    let op3 = FundOperation(to: publicKey, amount: BigInt(200), hint: hint, proof: proof, auditPart: nil)

    #expect(op1 == op2)
    #expect(op1 != op3)
  }

  /// Test TransferOperation equality
  @Test func transferOperationEquality() throws {
    // Generate real transfer proof for testing
    let privateKeySender = BigInt(111)
    let publicKeySender = GENERATOR.multiply(privateKeySender)
    let publicKeyReceiver = GENERATOR.multiply(BigInt(222))
    let initialBalance = BigInt(500)
    let transferAmount = BigInt(150)
    let _r = BigInt(99999)
    let initialCipherBalance = createCipherBalance(y: publicKeySender, amount: initialBalance, random: _r)
    let nonce = BigInt(3)
    let prefixData = GeneralPrefixData(chainId: BigInt(1), tongoAddress: BigInt(2))

    let transferResult = try proveTransfer(
      privateKey: privateKeySender,
      to: publicKeyReceiver,
      initialBalance: initialBalance,
      amountToTransfer: transferAmount,
      initialCipherBalance: initialCipherBalance,
      nonce: nonce,
      bitSize: 32,
      prefixData: prefixData
    )

    let hintTransfer = AEBalance(ciphertext: BigInt(111), nonce: BigInt(1))
    let hintLeftover = AEBalance(ciphertext: BigInt(222), nonce: BigInt(1))
    let proof = transferResult.proof

    let op1 = TransferOperation(
      from: publicKeySender,
      to: publicKeyReceiver,
      transferBalance: transferResult.inputs.transferBalance,
      transferBalanceSelf: transferResult.inputs.transferBalanceSelf,
      hintTransfer: hintTransfer,
      hintLeftover: hintLeftover,
      proof: proof,
      auditPart: nil,
      auditPartTransfer: nil
    )

    let op2 = TransferOperation(
      from: publicKeySender,
      to: publicKeyReceiver,
      transferBalance: transferResult.inputs.transferBalance,
      transferBalanceSelf: transferResult.inputs.transferBalanceSelf,
      hintTransfer: hintTransfer,
      hintLeftover: hintLeftover,
      proof: proof,
      auditPart: nil,
      auditPartTransfer: nil
    )

    #expect(op1 == op2)
  }
}
