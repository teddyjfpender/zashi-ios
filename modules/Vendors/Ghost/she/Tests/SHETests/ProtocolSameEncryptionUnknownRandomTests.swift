import Testing
import BigInt
@testable import SHE

/**
 * SameEncryptionUnknownRandom Protocol Tests
 * Reference: typescript-reference/she/tests/she.unit.ts:119-139
 */

struct ProtocolSameEncryptionUnknownRandomTests {
  /// Generator point (g)
  static let g = StarkCurve.generator

  // MARK: - Protocol Tests

  /// Test from TypeScript: typescript-reference/she/tests/she.unit.ts:119-139
  /// Inputs: secret1=91083092138, secret2=23820938209
  ///         unknownRandom=192308309213, amount=10983, random2=2093842934823
  ///         prefix=938292183
  @Test func sameEncryptionUnknownRandomReferenceVector() throws {
    let secret1 = BigInt(91083092138)
    let secret2 = BigInt(23820938209)

    let y1 = Self.g.multiply(secret1)
    let y2 = Self.g.multiply(secret2)

    let unknownRandom = BigInt(192308309213)
    let amount = BigInt(10983)

    // Create first ElGamal ciphertext with unknown random
    let L1 = Self.g.multiply(amount).add(y1.multiply(unknownRandom))
    let R1 = Self.g.multiply(unknownRandom)

    let random2 = BigInt(2093842934823)
    let prefix = BigInt(938292183)

    let (inputs, proof) = try sameEncryptionUnknownRandomProve(
      g: Self.g,
      secret1: secret1,
      y2: y2,
      L1: L1,
      R1: R1,
      message: amount,
      random2: random2,
      prefix: prefix
    )

    // Validate structure
    #expect(inputs.g == Self.g)
    #expect(inputs.y1 == y1)
    #expect(inputs.y2 == y2)
    #expect(inputs.L1 == L1)
    #expect(inputs.R1 == R1)
    #expect(proof.prefix == prefix)

    // Validate second ciphertext is correctly formed
    let expectedL2 = Self.g.multiply(amount).add(y2.multiply(random2))
    let expectedR2 = Self.g.multiply(random2)
    #expect(inputs.L2 == expectedL2)
    #expect(inputs.R2 == expectedR2)

    // Validate proof verifies
    #expect(sameEncryptionUnknownRandomVerifyWithPrefix(inputs: inputs, proof: proof))
  }

  /// Test with different values
  @Test func sameEncryptionUnknownRandomAlternative() throws {
    let secret1 = BigInt(12345)
    let secret2 = BigInt(67890)

    let y1 = Self.g.multiply(secret1)
    let y2 = Self.g.multiply(secret2)

    let unknownRandom = BigInt(11111)
    let amount = BigInt(999)

    let L1 = Self.g.multiply(amount).add(y1.multiply(unknownRandom))
    let R1 = Self.g.multiply(unknownRandom)

    let random2 = BigInt(22222)
    let prefix = BigInt(555)

    let (inputs, proof) = try sameEncryptionUnknownRandomProve(
      g: Self.g,
      secret1: secret1,
      y2: y2,
      L1: L1,
      R1: R1,
      message: amount,
      random2: random2,
      prefix: prefix
    )

    #expect(sameEncryptionUnknownRandomVerifyWithPrefix(inputs: inputs, proof: proof))
  }

  /// Test with zero message
  @Test func sameEncryptionUnknownRandomZeroMessage() throws {
    let secret1 = BigInt(99999)
    let secret2 = BigInt(88888)

    let y1 = Self.g.multiply(secret1)
    let y2 = Self.g.multiply(secret2)

    let unknownRandom = BigInt(33333)
    let amount = BigInt(0)

    let L1 = Self.g.multiply(amount).add(y1.multiply(unknownRandom))
    let R1 = Self.g.multiply(unknownRandom)

    let random2 = BigInt(44444)
    let prefix = BigInt(777)

    let (inputs, proof) = try sameEncryptionUnknownRandomProve(
      g: Self.g,
      secret1: secret1,
      y2: y2,
      L1: L1,
      R1: R1,
      message: amount,
      random2: random2,
      prefix: prefix
    )

    // For zero message, L1 should equal y1^unknownRandom
    let expectedL1 = y1.multiply(unknownRandom)
    #expect(inputs.L1 == expectedL1)

    #expect(sameEncryptionUnknownRandomVerifyWithPrefix(inputs: inputs, proof: proof))
  }

  /// Test precondition check: invalid ciphertext should be rejected
  @Test func sameEncryptionUnknownRandomInvalidCiphertext() {
    let secret1 = BigInt(111111)
    let secret2 = BigInt(222222)

    let y2 = Self.g.multiply(secret2)

    // Create an invalid ciphertext (doesn't match the message)
    let wrongRandom = BigInt(666)
    let L1 = Self.g.multiply(BigInt(123))  // Wrong message embedded
    let R1 = Self.g.multiply(wrongRandom)

    let amount = BigInt(555)  // Different from what's in L1
    let random2 = BigInt(777)
    let prefix = BigInt(888)

    #expect(throws: PreconditionError.self) {
      _ = try sameEncryptionUnknownRandomProve(
        g: Self.g,
        secret1: secret1,
        y2: y2,
        L1: L1,
        R1: R1,
        message: amount,
        random2: random2,
        prefix: prefix
      )
    }
  }

  /// Test that proof structure combines POE, POE2, and ElGamal
  @Test func sameEncryptionUnknownRandomProofStructure() throws {
    let secret1 = BigInt(555555)
    let secret2 = BigInt(666666)

    let y1 = Self.g.multiply(secret1)
    let y2 = Self.g.multiply(secret2)

    let unknownRandom = BigInt(77777)
    let amount = BigInt(888)

    let L1 = Self.g.multiply(amount).add(y1.multiply(unknownRandom))
    let R1 = Self.g.multiply(unknownRandom)

    let random2 = BigInt(99999)
    let prefix = BigInt(11111)

    let (inputs, proof) = try sameEncryptionUnknownRandomProve(
      g: Self.g,
      secret1: secret1,
      y2: y2,
      L1: L1,
      R1: R1,
      message: amount,
      random2: random2,
      prefix: prefix
    )

    // Verify all response values are non-zero
    #expect(proof.sx != BigInt(0))   // POE response
    #expect(proof.sb != BigInt(0))   // Message response
    #expect(proof.sr2 != BigInt(0))  // Random2 response

    // Verify the proof contains all required commitments
    #expect(!proof.Ax.isIdentity)   // POE commitment
    #expect(!proof.AL1.isIdentity)  // POE2 commitment
    #expect(!proof.AL2.isIdentity)  // ElGamal L commitment
    #expect(!proof.AR2.isIdentity)  // ElGamal R commitment

    #expect(sameEncryptionUnknownRandomVerifyWithPrefix(inputs: inputs, proof: proof))
  }

  /// Test with large values
  @Test func sameEncryptionUnknownRandomLargeValues() throws {
    let secret1 = BigInt("123456789012345678901234567890")
    let secret2 = BigInt("987654321098765432109876543210")

    let y1 = Self.g.multiply(secret1)
    let y2 = Self.g.multiply(secret2)

    let unknownRandom = BigInt(111111111)
    let amount = BigInt(999999)

    let L1 = Self.g.multiply(amount).add(y1.multiply(unknownRandom))
    let R1 = Self.g.multiply(unknownRandom)

    let random2 = BigInt(222222222)
    let prefix = BigInt(333333)

    let (inputs, proof) = try sameEncryptionUnknownRandomProve(
      g: Self.g,
      secret1: secret1,
      y2: y2,
      L1: L1,
      R1: R1,
      message: amount,
      random2: random2,
      prefix: prefix
    )

    #expect(sameEncryptionUnknownRandomVerifyWithPrefix(inputs: inputs, proof: proof))
  }
}
