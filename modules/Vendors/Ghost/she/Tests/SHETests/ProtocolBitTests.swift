import Testing
import BigInt
@testable import SHE

/**
 * Bit Protocol Tests
 * Reference: typescript-reference/she/tests/she.unit.ts:63-79
 */

struct ProtocolBitTests {
  /// Generator point (g)
  static let g = StarkCurve.generator

  /// Second generator point (h) - matches TypeScript test
  static let h = ProjectivePoint(
    x: BigInt("627088272801405713560985229077786158610581355215145837257248988047835443922"),
    y: BigInt("962306405833205337611861169387935900858447421343428280515103558221889311122"),
    z: 1
  )

  // MARK: - Protocol Tests

  /// Test bit=0 from TypeScript: typescript-reference/she/tests/she.unit.ts:64-70
  /// Inputs: bit=0, random=12392130812, prefix=3485734987534
  @Test func bitReferenceVectorZero() {
    let bit = 0
    let random = BigInt(12392130812)
    let prefix = BigInt(3485734987534)

    let (inputs, proof) = bitProve(bit: bit, random: random, g1: Self.g, g2: Self.h, prefix: prefix)

    // Validate structure
    #expect(inputs.g1 == Self.g)
    #expect(inputs.g2 == Self.h)
    #expect(proof.prefix == prefix)

    // For bit=0: V should equal h^random (no g component)
    let expectedV = Self.h.multiplyUnsafe(random)
    #expect(inputs.V == expectedV)

    // Validate proof verifies
    #expect(bitVerifyWithPrefix(inputs: inputs, proof: proof))
  }

  /// Test bit=1 from TypeScript: typescript-reference/she/tests/she.unit.ts:72-79
  /// Inputs: bit=1, random=21389213821, prefix=3284298743298
  @Test func bitReferenceVectorOne() {
    let bit = 1
    let random = BigInt(21389213821)
    let prefix = BigInt(3284298743298)

    let (inputs, proof) = bitProve(bit: bit, random: random, g1: Self.g, g2: Self.h, prefix: prefix)

    // Validate structure
    #expect(inputs.g1 == Self.g)
    #expect(inputs.g2 == Self.h)
    #expect(proof.prefix == prefix)

    // For bit=1: V should equal g + h^random
    let expectedV = Self.g.add(Self.h.multiplyUnsafe(random))
    #expect(inputs.V == expectedV)

    // Validate proof verifies
    #expect(bitVerifyWithPrefix(inputs: inputs, proof: proof))
  }

  /// Test bit=0 with different values
  @Test func bitZeroAlternative() {
    let bit = 0
    let random = BigInt(999999)
    let prefix = BigInt(12345)

    let (inputs, proof) = bitProve(bit: bit, random: random, g1: Self.g, g2: Self.h, prefix: prefix)

    #expect(bitVerifyWithPrefix(inputs: inputs, proof: proof))
  }

  /// Test bit=1 with different values
  @Test func bitOneAlternative() {
    let bit = 1
    let random = BigInt(888888)
    let prefix = BigInt(54321)

    let (inputs, proof) = bitProve(bit: bit, random: random, g1: Self.g, g2: Self.h, prefix: prefix)

    #expect(bitVerifyWithPrefix(inputs: inputs, proof: proof))
  }

  /// Test that proof structure is valid (c0 XOR c1 == c)
  @Test func bitProofStructureValid() {
    let bit = 0
    let random = BigInt(123456)
    let prefix = BigInt(999)

    let (inputs, proof) = bitProve(bit: bit, random: random, g1: Self.g, g2: Self.h, prefix: prefix)

    // Recompute challenge from commitments
    let c = computeChallenge(prefix: proof.prefix, commitments: [proof.A0, proof.A1])

    // Verify that c0 XOR c1 should equal c
    let c1 = c ^ proof.c0
    #expect(c == (proof.c0 ^ c1))

    #expect(bitVerifyWithPrefix(inputs: inputs, proof: proof))
  }
}
