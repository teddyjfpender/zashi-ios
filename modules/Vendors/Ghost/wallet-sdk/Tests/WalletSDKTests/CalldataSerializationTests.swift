import Testing
import Foundation
import BigInt
@testable import Tongo
@testable import WalletSDK

/// Tests for toSerializable() method equivalence with TypeScript toCalldata() parameter format
/// These tests verify that Swift serialization produces the exact same structure as TypeScript
/// Reference: typescript-reference/tongo-sdk/src/operations/
struct CalldataSerializationTests {

  // MARK: - Helper Functions

  /// Validate ProjectivePoint serialization format
  func validatePointSerialization(_ dict: [String: Any]?, description: String) {
    #expect(dict != nil, "\(description): point should not be nil")
    guard let pointDict = dict as? [String: String] else {
      Issue.record("\(description): point should be [String: String]")
      return
    }

    // Should have exactly x and y keys
    #expect(pointDict.keys.count == 2, "\(description): should have exactly 2 keys")
    #expect(pointDict["x"] != nil, "\(description): should have 'x' key")
    #expect(pointDict["y"] != nil, "\(description): should have 'y' key")

    // Values should be numeric strings
    if let x = pointDict["x"] {
      #expect(BigInt(x) != nil, "\(description): x should be valid BigInt string")
    }
    if let y = pointDict["y"] {
      #expect(BigInt(y) != nil, "\(description): y should be valid BigInt string")
    }
  }

  /// Validate CipherBalance serialization format
  func validateCipherBalanceSerialization(_ dict: [String: Any]?, description: String) {
    #expect(dict != nil, "\(description): cipher balance should not be nil")
    guard let cbDict = dict else { return }

    // Should have L and R points
    #expect(cbDict["L"] != nil, "\(description): should have 'L' key")
    #expect(cbDict["R"] != nil, "\(description): should have 'R' key")

    // Validate point structures
    validatePointSerialization(cbDict["L"] as? [String: Any], description: "\(description).L")
    validatePointSerialization(cbDict["R"] as? [String: Any], description: "\(description).R")
  }

  /// Validate AEBalance serialization format
  func validateAEBalanceSerialization(_ dict: [String: Any]?, description: String) {
    #expect(dict != nil, "\(description): AE balance should not be nil")
    guard let aeDict = dict as? [String: String] else {
      Issue.record("\(description): AE balance should be [String: String]")
      return
    }

    // Should have ciphertext and nonce
    #expect(aeDict.keys.count == 2, "\(description): should have exactly 2 keys")
    #expect(aeDict["ciphertext"] != nil, "\(description): should have 'ciphertext' key")
    #expect(aeDict["nonce"] != nil, "\(description): should have 'nonce' key")

    // Values should be numeric strings
    if let ct = aeDict["ciphertext"] {
      #expect(BigInt(ct) != nil, "\(description): ciphertext should be valid BigInt string")
    }
    if let n = aeDict["nonce"] {
      #expect(BigInt(n) != nil, "\(description): nonce should be valid BigInt string")
    }
  }

  /// Validate ProofOfFund serialization format
  func validateFundProofSerialization(_ dict: [String: Any]?, description: String) {
    #expect(dict != nil, "\(description): proof should not be nil")
    guard let proofDict = dict else { return }

    // Should have Ax (point) and sx (scalar)
    #expect(proofDict["Ax"] != nil, "\(description): should have 'Ax' key")
    #expect(proofDict["sx"] != nil, "\(description): should have 'sx' key")

    validatePointSerialization(proofDict["Ax"] as? [String: Any], description: "\(description).Ax")

    if let sx = proofDict["sx"] as? String {
      #expect(BigInt(sx) != nil, "\(description): sx should be valid BigInt string")
    }
  }

  /// Validate ProofOfRollover serialization format
  func validateRolloverProofSerialization(_ dict: [String: Any]?, description: String) {
    #expect(dict != nil, "\(description): proof should not be nil")
    guard let proofDict = dict else { return }

    // Should have Ax (point) and sx (scalar)
    #expect(proofDict["Ax"] != nil, "\(description): should have 'Ax' key")
    #expect(proofDict["sx"] != nil, "\(description): should have 'sx' key")

    validatePointSerialization(proofDict["Ax"] as? [String: Any], description: "\(description).Ax")

    if let sx = proofDict["sx"] as? String {
      #expect(BigInt(sx) != nil, "\(description): sx should be valid BigInt string")
    }
  }

  /// Validate ProofOfWithdraw serialization format
  func validateWithdrawProofSerialization(_ dict: [String: Any]?, description: String) {
    #expect(dict != nil, "\(description): proof should not be nil")
    guard let proofDict = dict else { return }

    // Should have Ax, Ar, A, Av (points) and sx, sb, sr (scalars) and Raux, range
    #expect(proofDict["Ax"] != nil, "\(description): should have 'Ax' key")
    #expect(proofDict["Ar"] != nil, "\(description): should have 'Ar' key")
    #expect(proofDict["A"] != nil, "\(description): should have 'A' key")
    #expect(proofDict["Av"] != nil, "\(description): should have 'Av' key")
    #expect(proofDict["sx"] != nil, "\(description): should have 'sx' key")
    #expect(proofDict["sb"] != nil, "\(description): should have 'sb' key")
    #expect(proofDict["sr"] != nil, "\(description): should have 'sr' key")

    validatePointSerialization(proofDict["Ax"] as? [String: Any], description: "\(description).Ax")
    validatePointSerialization(proofDict["Ar"] as? [String: Any], description: "\(description).Ar")
    validatePointSerialization(proofDict["A"] as? [String: Any], description: "\(description).A")
    validatePointSerialization(proofDict["Av"] as? [String: Any], description: "\(description).Av")

    if let sx = proofDict["sx"] as? String {
      #expect(BigInt(sx) != nil, "\(description): sx should be valid BigInt string")
    }
    if let sb = proofDict["sb"] as? String {
      #expect(BigInt(sb) != nil, "\(description): sb should be valid BigInt string")
    }
    if let sr = proofDict["sr"] as? String {
      #expect(BigInt(sr) != nil, "\(description): sr should be valid BigInt string")
    }
  }

  /// Validate ProofOfRagequit serialization format
  func validateRagequitProofSerialization(_ dict: [String: Any]?, description: String) {
    #expect(dict != nil, "\(description): proof should not be nil")
    guard let proofDict = dict else { return }

    // Should have Ax, AR (points) and sx (scalar)
    #expect(proofDict["Ax"] != nil, "\(description): should have 'Ax' key")
    #expect(proofDict["AR"] != nil, "\(description): should have 'AR' key")
    #expect(proofDict["sx"] != nil, "\(description): should have 'sx' key")

    validatePointSerialization(proofDict["Ax"] as? [String: Any], description: "\(description).Ax")
    validatePointSerialization(proofDict["AR"] as? [String: Any], description: "\(description).AR")

    if let sx = proofDict["sx"] as? String {
      #expect(BigInt(sx) != nil, "\(description): sx should be valid BigInt string")
    }
  }

  // MARK: - FundOperation Serialization Tests

  /// Test FundOperation toSerializable() format matches TypeScript
  @Test func fundOperationSerializationFormat() throws {
    // Create test operation
    let privateKey = BigInt(12345)
    let publicKey = GENERATOR.multiply(privateKey)
    let initialBalance = BigInt(50)
    let amountToFund = BigInt(100)
    let _r = BigInt(98765)
    let initialCipherBalance = createCipherBalance(y: publicKey, amount: initialBalance, random: _r)
    let nonce = BigInt(1)
    let prefixData = GeneralPrefixData(chainId: BigInt(1111), tongoAddress: BigInt(22222))

    let fundResult = try proveFund(
      privateKey: privateKey,
      amountToFund: amountToFund,
      initialBalance: initialBalance,
      initialCipherBalance: initialCipherBalance,
      nonce: nonce,
      prefixData: prefixData
    )

    let hint = AEBalance(ciphertext: BigInt(999), nonce: nonce + 1)

    let operation = FundOperation(
      to: publicKey,
      amount: amountToFund,
      hint: hint,
      proof: fundResult.proof,
      auditPart: nil
    )

    // Get serialized output
    let serialized = operation.toSerializable()

    // Validate structure matches TypeScript format
    // Reference: typescript-reference/tongo-sdk/src/operations/fund.ts:55-65

    // Should have exactly these keys: to, amount, hint, proof, auditPart
    let expectedKeys = Set(["to", "amount", "hint", "proof", "auditPart"])
    let actualKeys = Set(serialized.keys)
    #expect(actualKeys == expectedKeys, "Should have exact keys: \(expectedKeys)")

    // Validate 'to' is a Point
    validatePointSerialization(serialized["to"] as? [String: Any], description: "FundOperation.to")

    // Validate 'amount' is a string
    #expect(serialized["amount"] is String, "'amount' should be String")
    if let amount = serialized["amount"] as? String {
      #expect(amount == amountToFund.description, "'amount' should match")
      #expect(BigInt(amount) == amountToFund, "'amount' should be valid BigInt")
    }

    // Validate 'hint' is an AEBalance
    validateAEBalanceSerialization(serialized["hint"] as? [String: Any], description: "FundOperation.hint")

    // Validate 'proof' structure
    validateFundProofSerialization(serialized["proof"] as? [String: Any], description: "FundOperation.proof")

    // Validate 'auditPart' is null when not present
    #expect(serialized["auditPart"] is NSNull, "'auditPart' should be NSNull when nil")
  }

  /// Test FundOperation serialization with audit part
  @Test func fundOperationWithAuditSerialization() throws {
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

    // Create audit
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

    let serialized = operation.toSerializable()

    // Validate auditPart is present and structured correctly
    #expect(!(serialized["auditPart"] is NSNull), "'auditPart' should not be NSNull")
    guard let auditDict = serialized["auditPart"] as? [String: Any] else {
      Issue.record("'auditPart' should be dictionary")
      return
    }

    // Audit should have: auditedBalance, hint, proof
    #expect(auditDict["auditedBalance"] != nil, "Audit should have 'auditedBalance'")
    #expect(auditDict["hint"] != nil, "Audit should have 'hint'")
    #expect(auditDict["proof"] != nil, "Audit should have 'proof'")

    validateCipherBalanceSerialization(auditDict["auditedBalance"] as? [String: Any], description: "Audit.auditedBalance")
    validateAEBalanceSerialization(auditDict["hint"] as? [String: Any], description: "Audit.hint")
  }

  // MARK: - TransferOperation Serialization Tests

  /// Test TransferOperation toSerializable() format matches TypeScript
  @Test func transferOperationSerializationFormat() throws {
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

    let serialized = operation.toSerializable()

    // Validate structure matches TypeScript format
    // Reference: typescript-reference/tongo-sdk/src/operations/transfer.ts:79-93

    let expectedKeys = Set(["from", "to", "transferBalance", "transferBalanceSelf",
                           "hintTransfer", "hintLeftover", "proof", "auditPart", "auditPartTransfer"])
    let actualKeys = Set(serialized.keys)
    #expect(actualKeys == expectedKeys, "Should have exact keys: \(expectedKeys)")

    // Validate points
    validatePointSerialization(serialized["from"] as? [String: Any], description: "TransferOperation.from")
    validatePointSerialization(serialized["to"] as? [String: Any], description: "TransferOperation.to")

    // Validate cipher balances
    validateCipherBalanceSerialization(serialized["transferBalance"] as? [String: Any], description: "TransferOperation.transferBalance")
    validateCipherBalanceSerialization(serialized["transferBalanceSelf"] as? [String: Any], description: "TransferOperation.transferBalanceSelf")

    // Validate AE balances
    validateAEBalanceSerialization(serialized["hintTransfer"] as? [String: Any], description: "TransferOperation.hintTransfer")
    validateAEBalanceSerialization(serialized["hintLeftover"] as? [String: Any], description: "TransferOperation.hintLeftover")

    // Validate proof exists (complex structure, just check presence)
    #expect(serialized["proof"] != nil, "proof should exist")

    // Validate null audits
    #expect(serialized["auditPart"] is NSNull, "'auditPart' should be NSNull")
    #expect(serialized["auditPartTransfer"] is NSNull, "'auditPartTransfer' should be NSNull")
  }

  // MARK: - RolloverOperation Serialization Tests

  /// Test RolloverOperation toSerializable() format matches TypeScript
  @Test func rolloverOperationSerializationFormat() throws {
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

    let serialized = operation.toSerializable()

    // Validate structure matches TypeScript format
    // Reference: typescript-reference/tongo-sdk/src/operations/rollover.ts:40-42

    let expectedKeys = Set(["to", "hint", "proof"])
    let actualKeys = Set(serialized.keys)
    #expect(actualKeys == expectedKeys, "Should have exact keys: \(expectedKeys)")

    // Validate point
    validatePointSerialization(serialized["to"] as? [String: Any], description: "RolloverOperation.to")

    // Validate hint
    validateAEBalanceSerialization(serialized["hint"] as? [String: Any], description: "RolloverOperation.hint")

    // Validate proof
    validateRolloverProofSerialization(serialized["proof"] as? [String: Any], description: "RolloverOperation.proof")
  }

  // MARK: - WithdrawOperation Serialization Tests

  /// Test WithdrawOperation toSerializable() format matches TypeScript
  @Test func withdrawOperationSerializationFormat() throws {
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

    let serialized = operation.toSerializable()

    // Validate structure matches TypeScript format
    // Reference: typescript-reference/tongo-sdk/src/operations/withdraw.ts:53-64

    let expectedKeys = Set(["from", "to", "amount", "hint", "proof", "auditPart"])
    let actualKeys = Set(serialized.keys)
    #expect(actualKeys == expectedKeys, "Should have exact keys: \(expectedKeys)")

    // Validate from point
    validatePointSerialization(serialized["from"] as? [String: Any], description: "WithdrawOperation.from")

    // Validate to address (should be hex string with 0x prefix)
    #expect(serialized["to"] is String, "'to' should be String")
    if let to = serialized["to"] as? String {
      #expect(to.hasPrefix("0x"), "'to' should have 0x prefix")
      #expect(BigInt(to.dropFirst(2), radix: 16) == toAddress, "'to' should match address")
    }

    // Validate amount
    #expect(serialized["amount"] is String, "'amount' should be String")
    if let amount = serialized["amount"] as? String {
      #expect(BigInt(amount) == withdrawAmount, "'amount' should match")
    }

    // Validate hint
    validateAEBalanceSerialization(serialized["hint"] as? [String: Any], description: "WithdrawOperation.hint")

    // Validate proof
    validateWithdrawProofSerialization(serialized["proof"] as? [String: Any], description: "WithdrawOperation.proof")

    // Validate null audit
    #expect(serialized["auditPart"] is NSNull, "'auditPart' should be NSNull")
  }

  // MARK: - RagequitOperation Serialization Tests

  /// Test RagequitOperation toSerializable() format matches TypeScript
  @Test func ragequitOperationSerializationFormat() throws {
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

    let serialized = operation.toSerializable()

    // Validate structure matches TypeScript format
    // Reference: typescript-reference/tongo-sdk/src/operations/ragequit.ts:53-64

    let expectedKeys = Set(["from", "to", "amount", "hint", "proof", "auditPart"])
    let actualKeys = Set(serialized.keys)
    #expect(actualKeys == expectedKeys, "Should have exact keys: \(expectedKeys)")

    // Validate from point
    validatePointSerialization(serialized["from"] as? [String: Any], description: "RagequitOperation.from")

    // Validate to address
    #expect(serialized["to"] is String, "'to' should be String")
    if let to = serialized["to"] as? String {
      #expect(to.hasPrefix("0x"), "'to' should have 0x prefix")
      #expect(BigInt(to.dropFirst(2), radix: 16) == toAddress, "'to' should match address")
    }

    // Validate amount
    #expect(serialized["amount"] is String, "'amount' should be String")
    if let amount = serialized["amount"] as? String {
      #expect(BigInt(amount) == currentBalance, "'amount' should match")
    }

    // Validate hint
    validateAEBalanceSerialization(serialized["hint"] as? [String: Any], description: "RagequitOperation.hint")

    // Validate proof
    validateRagequitProofSerialization(serialized["proof"] as? [String: Any], description: "RagequitOperation.proof")

    // Validate null audit
    #expect(serialized["auditPart"] is NSNull, "'auditPart' should be NSNull")
  }

  // MARK: - Cross-Format Validation Tests

  /// Test that point serialization is consistent across all operations
  @Test func pointSerializationConsistency() {
    let privateKey = BigInt(123)
    let publicKey = GENERATOR.multiply(privateKey)

    // Serialize the same point in different contexts
    let fundOp = FundOperation(
      to: publicKey,
      amount: BigInt(100),
      hint: AEBalance(ciphertext: BigInt(1), nonce: BigInt(1)),
      proof: ProofOfFund(Ax: GENERATOR, sx: BigInt(1)),
      auditPart: nil
    )

    let rolloverOp = RolloverOperation(
      to: publicKey,
      hint: AEBalance(ciphertext: BigInt(1), nonce: BigInt(1)),
      proof: ProofOfRollover(Ax: GENERATOR, sx: BigInt(1))
    )

    let fundSerialized = fundOp.toSerializable()
    let rolloverSerialized = rolloverOp.toSerializable()

    // Extract serialized points
    guard let fundTo = fundSerialized["to"] as? [String: String],
          let rolloverTo = rolloverSerialized["to"] as? [String: String] else {
      Issue.record("Failed to extract points")
      return
    }

    // Same point should serialize identically
    #expect(fundTo["x"] == rolloverTo["x"], "Same point x should match")
    #expect(fundTo["y"] == rolloverTo["y"], "Same point y should match")
  }

  /// Test that amount serialization is consistent
  @Test func amountSerializationConsistency() {
    let amount = BigInt("12345678901234567890")

    let fundOp1 = FundOperation(
      to: GENERATOR,
      amount: amount,
      hint: AEBalance(ciphertext: BigInt(1), nonce: BigInt(1)),
      proof: ProofOfFund(Ax: GENERATOR, sx: BigInt(1)),
      auditPart: nil
    )

    let fundOp2 = FundOperation(
      to: GENERATOR.multiply(BigInt(2)),  // Different point
      amount: amount,  // Same amount
      hint: AEBalance(ciphertext: BigInt(2), nonce: BigInt(2)),
      proof: ProofOfFund(Ax: GENERATOR.multiply(BigInt(3)), sx: BigInt(2)),
      auditPart: nil
    )

    let fundSerialized1 = fundOp1.toSerializable()
    let fundSerialized2 = fundOp2.toSerializable()

    // Amounts should serialize identically
    #expect(fundSerialized1["amount"] as? String == fundSerialized2["amount"] as? String)
    #expect(fundSerialized1["amount"] as? String == amount.description)
  }
}
