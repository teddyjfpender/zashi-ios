import Testing
import BigInt
@testable import SHE

/**
 * PoeN Protocol Tests
 * Reference: typescript-reference/she/tests/she.unit.ts:44-61
 */

struct ProtocolPoeNTests {
  /// Generator point (g)
  static let g = StarkCurve.generator

  // MARK: - Protocol Tests

  /// Test from TypeScript: typescript-reference/she/tests/she.unit.ts:44-61
  /// Inputs: secret1=189798237, secret2=298093248, secret3=2304823904
  ///         scalars=[1092831923, 18238123, 838473284], prefix=23428349723
  @Test func poeNReferenceVector() throws {
    // Generate generators from secrets (matching TypeScript)
    let secret1 = BigInt(189798237)
    let secret2 = BigInt(298093248)
    let secret3 = BigInt(2304823904)

    let g1 = Self.g.multiply(secret1)
    let g2 = Self.g.multiply(secret2)
    let g3 = Self.g.multiply(secret3)

    let generators = [g1, g2, g3]
    let scalars = [BigInt(1092831923), BigInt(18238123), BigInt(838473284)]
    let prefix = BigInt(23428349723)

    // Generate proof
    let (inputs, proof) = try poeNProve(scalars: scalars, generators: generators, prefix: prefix)

    // Validate structure
    #expect(inputs.generators == generators)
    #expect(proof.prefix == prefix)
    #expect(proof.ss.count == scalars.count)

    // Validate proof verifies
    #expect(poeNVerifyWithPrefix(inputs: inputs, proof: proof))
  }

  /// Test with different number of generators
  @Test func poeNMultipleGenerators() throws {
    let generators = [Self.g, Self.g.multiply(BigInt(2)), Self.g.multiply(BigInt(3))]
    let scalars = [BigInt(100), BigInt(200), BigInt(300)]
    let prefix = BigInt(999)

    let (inputs, proof) = try poeNProve(scalars: scalars, generators: generators, prefix: prefix)

    #expect(poeNVerifyWithPrefix(inputs: inputs, proof: proof))
  }

  /// Test with large number of generators (5)
  @Test func poeNFiveGenerators() throws {
    let generators = (0..<5).map { Self.g.multiply(BigInt($0 + 1)) }
    let scalars = (0..<5).map { BigInt($0 * 100 + 50) }
    let prefix = BigInt(12345)

    let (inputs, proof) = try poeNProve(scalars: scalars, generators: generators, prefix: prefix)

    #expect(poeNVerifyWithPrefix(inputs: inputs, proof: proof))
  }

  /// Test that mismatched lengths are rejected
  @Test func poeNLengthMismatch() {
    let generators = [Self.g, Self.g.multiply(BigInt(2))]
    let scalars = [BigInt(100), BigInt(200), BigInt(300)]  // Different length!
    let prefix = BigInt(999)

    #expect(throws: LengthMismatchError.self) {
      _ = try poeNProve(scalars: scalars, generators: generators, prefix: prefix)
    }
  }
}
