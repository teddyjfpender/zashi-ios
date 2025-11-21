import Testing
import BigInt
@testable import SHE

/**
 * SameEncryption Protocol Tests
 * Reference: typescript-reference/she/tests/she.unit.ts:101-117
 */

struct ProtocolSameEncryptionTests {
  /// Generator point (g)
  static let g = StarkCurve.generator

  // MARK: - Protocol Tests

  /// Test from TypeScript: typescript-reference/she/tests/she.unit.ts:101-117
  /// Inputs: secret1=91083092138, secret2=23820938209
  ///         amount=10983, r1=192308309213, r2=2093842934823, prefix=938292183
  @Test func sameEncryptionReferenceVector() {
    let secret1 = BigInt(91083092138)
    let secret2 = BigInt(23820938209)

    let y1 = Self.g.multiply(secret1)
    let y2 = Self.g.multiply(secret2)

    let amount = BigInt(10983)
    let r1 = BigInt(192308309213)
    let r2 = BigInt(2093842934823)
    let prefix = BigInt(938292183)

    let (inputs, proof) = sameEncryptionProve(
      g: Self.g,
      y1: y1,
      y2: y2,
      message: amount,
      random1: r1,
      random2: r2,
      prefix: prefix
    )

    // Validate structure
    #expect(inputs.g == Self.g)
    #expect(inputs.y1 == y1)
    #expect(inputs.y2 == y2)
    #expect(proof.prefix == prefix)

    // Validate ciphertexts are correctly formed
    let expectedL1 = Self.g.multiply(amount).add(y1.multiply(r1))
    let expectedR1 = Self.g.multiply(r1)
    #expect(inputs.L1 == expectedL1)
    #expect(inputs.R1 == expectedR1)

    let expectedL2 = Self.g.multiply(amount).add(y2.multiply(r2))
    let expectedR2 = Self.g.multiply(r2)
    #expect(inputs.L2 == expectedL2)
    #expect(inputs.R2 == expectedR2)

    // Validate proof verifies
    #expect(sameEncryptionVerifyWithPrefix(inputs: inputs, proof: proof))
  }

  /// Test with different values
  @Test func sameEncryptionAlternative() {
    let secret1 = BigInt(12345)
    let secret2 = BigInt(67890)

    let y1 = Self.g.multiply(secret1)
    let y2 = Self.g.multiply(secret2)

    let amount = BigInt(999)
    let r1 = BigInt(11111)
    let r2 = BigInt(22222)
    let prefix = BigInt(555)

    let (inputs, proof) = sameEncryptionProve(
      g: Self.g,
      y1: y1,
      y2: y2,
      message: amount,
      random1: r1,
      random2: r2,
      prefix: prefix
    )

    #expect(sameEncryptionVerifyWithPrefix(inputs: inputs, proof: proof))
  }

  /// Test with zero message
  @Test func sameEncryptionZeroMessage() {
    let secret1 = BigInt(99999)
    let secret2 = BigInt(88888)

    let y1 = Self.g.multiply(secret1)
    let y2 = Self.g.multiply(secret2)

    let amount = BigInt(0)
    let r1 = BigInt(33333)
    let r2 = BigInt(44444)
    let prefix = BigInt(777)

    let (inputs, proof) = sameEncryptionProve(
      g: Self.g,
      y1: y1,
      y2: y2,
      message: amount,
      random1: r1,
      random2: r2,
      prefix: prefix
    )

    // For zero message, L should equal g^0 * y^r = y^r
    let expectedL1 = y1.multiply(r1)
    #expect(inputs.L1 == expectedL1)

    let expectedL2 = y2.multiply(r2)
    #expect(inputs.L2 == expectedL2)

    #expect(sameEncryptionVerifyWithPrefix(inputs: inputs, proof: proof))
  }

  /// Test that both encryptions use the same sb (message response)
  @Test func sameEncryptionSameMessageResponse() {
    let secret1 = BigInt(111111)
    let secret2 = BigInt(222222)

    let y1 = Self.g.multiply(secret1)
    let y2 = Self.g.multiply(secret2)

    let amount = BigInt(555)
    let r1 = BigInt(666)
    let r2 = BigInt(777)
    let prefix = BigInt(888)

    let (inputs, proof) = sameEncryptionProve(
      g: Self.g,
      y1: y1,
      y2: y2,
      message: amount,
      random1: r1,
      random2: r2,
      prefix: prefix
    )

    // The key property: both encryptions should use the same sb value
    // (which proves they encrypt the same message)
    #expect(proof.sb != BigInt(0))  // sb should be non-zero
    #expect(proof.sr1 != proof.sr2)  // Different randoms should give different sr values

    #expect(sameEncryptionVerifyWithPrefix(inputs: inputs, proof: proof))
  }

  /// Test with large values
  @Test func sameEncryptionLargeValues() {
    let secret1 = BigInt("123456789012345678901234567890")
    let secret2 = BigInt("987654321098765432109876543210")

    let y1 = Self.g.multiply(secret1)
    let y2 = Self.g.multiply(secret2)

    let amount = BigInt(999999)
    let r1 = BigInt(111111)
    let r2 = BigInt(222222)
    let prefix = BigInt(333333)

    let (inputs, proof) = sameEncryptionProve(
      g: Self.g,
      y1: y1,
      y2: y2,
      message: amount,
      random1: r1,
      random2: r2,
      prefix: prefix
    )

    #expect(sameEncryptionVerifyWithPrefix(inputs: inputs, proof: proof))
  }
}
