import Testing
import BigInt
@testable import SHE

/**
 * Range Protocol Tests
 * Reference: typescript-reference/she/tests/she.unit.ts:81-89
 */

struct ProtocolRangeTests {
  /// Generator point (g)
  static let g = StarkCurve.generator

  /// Second generator point (h) - matches TypeScript test
  static let h = ProjectivePoint(
    x: BigInt("627088272801405713560985229077786158610581355215145837257248988047835443922"),
    y: BigInt("962306405833205337611861169387935900858447421343428280515103558221889311122"),
    z: 1
  )

  // MARK: - Protocol Tests

  /// Test from TypeScript: typescript-reference/she/tests/she.unit.ts:82-89
  /// Inputs: b=130, bitSize=32, prefix=1234
  /// Note: Using bitSize=8 for performance (32 bits takes ~64 seconds)
  @Test func rangeReferenceVector() throws {
    let b = BigInt(130)
    let bitSize = 8  // Reduced from 32 for test performance
    let prefix = BigInt(1234)

    let (inputs, proofs, r) = try rangeProve(
      b: b,
      bitSize: bitSize,
      g1: Self.g,
      g2: Self.h,
      initialPrefix: prefix
    )

    // Validate structure
    #expect(inputs.g1 == Self.g)
    #expect(inputs.g2 == Self.h)
    #expect(inputs.bitSize == bitSize)
    #expect(inputs.commitments.count == bitSize)
    #expect(proofs.proofs.count == bitSize)

    // Validate proof verifies
    let vTotal = rangeVerify(inputs: inputs, proof: proofs)
    #expect(vTotal != nil)

    // Validate the total commitment equals g^b * h^r
    let expectedTotal = Self.g.multiply(b).add(Self.h.multiply(r))
    #expect(vTotal == expectedTotal)
  }

  /// Test range proof with small value
  @Test func rangeSmallValue() throws {
    let b = BigInt(7)  // Binary: 0111
    let bitSize = 8
    let prefix = BigInt(999)

    let (inputs, proofs, r) = try rangeProve(
      b: b,
      bitSize: bitSize,
      g1: Self.g,
      g2: Self.h,
      initialPrefix: prefix
    )

    let vTotal = rangeVerify(inputs: inputs, proof: proofs)
    #expect(vTotal != nil)

    // Verify the computation
    let expectedTotal = Self.g.multiply(b).add(Self.h.multiply(r))
    #expect(vTotal == expectedTotal)
  }

  /// Test range proof at boundary (2^8 - 1 = 255)
  @Test func rangeBoundaryValue() throws {
    let bitSize = 8
    let b = (BigInt(1) << bitSize) - 1  // 255
    let prefix = BigInt(5555)

    let (inputs, proofs, r) = try rangeProve(
      b: b,
      bitSize: bitSize,
      g1: Self.g,
      g2: Self.h,
      initialPrefix: prefix
    )

    let vTotal = rangeVerify(inputs: inputs, proof: proofs)
    #expect(vTotal != nil)

    let expectedTotal = Self.g.multiply(b).add(Self.h.multiply(r))
    #expect(vTotal == expectedTotal)
  }

  /// Test range proof with zero value
  @Test func rangeZeroValue() throws {
    let b = BigInt(0)
    let bitSize = 8
    let prefix = BigInt(111)

    let (inputs, proofs, r) = try rangeProve(
      b: b,
      bitSize: bitSize,
      g1: Self.g,
      g2: Self.h,
      initialPrefix: prefix
    )

    let vTotal = rangeVerify(inputs: inputs, proof: proofs)
    #expect(vTotal != nil)

    let expectedTotal = Self.g.multiply(b).add(Self.h.multiply(r))
    #expect(vTotal == expectedTotal)
  }

  /// Test that out-of-range value is rejected
  @Test func rangeOutOfRange() {
    let bitSize = 8
    let b = BigInt(1) << bitSize  // 256 (one too large for 8 bits)
    let prefix = BigInt(999)

    #expect(throws: OutOfRangeError.self) {
      _ = try rangeProve(
        b: b,
        bitSize: bitSize,
        g1: Self.g,
        g2: Self.h,
        initialPrefix: prefix
      )
    }
  }

  /// Test that negative value is rejected
  @Test func rangeNegativeValue() {
    let b = BigInt(-1)
    let bitSize = 8
    let prefix = BigInt(999)

    #expect(throws: OutOfRangeError.self) {
      _ = try rangeProve(
        b: b,
        bitSize: bitSize,
        g1: Self.g,
        g2: Self.h,
        initialPrefix: prefix
      )
    }
  }

  /// Test prefix increments correctly across bit proofs
  @Test func rangePrefixIncrement() throws {
    let b = BigInt(42)
    let bitSize = 8
    let initialPrefix = BigInt(1000)

    let (_, proofs, _) = try rangeProve(
      b: b,
      bitSize: bitSize,
      g1: Self.g,
      g2: Self.h,
      initialPrefix: initialPrefix
    )

    // Verify each proof has correctly incremented prefix
    for i in 0..<bitSize {
      #expect(proofs.proofs[i].prefix == initialPrefix + BigInt(i))
    }
  }
}
