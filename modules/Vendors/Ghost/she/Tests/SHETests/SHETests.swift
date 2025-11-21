import Testing
import BigInt
@testable import SHE

/// Test generators matching TypeScript implementation
/// These use the same coordinates as the TypeScript test suite
let g = StarkCurve.generator

/// Second generator point (h) - matches TypeScript test
let h = ProjectivePoint(
  x: BigInt("627088272801405713560985229077786158610581355215145837257248988047835443922"),
  y: BigInt("962306405833205337611861169387935900858447421343428280515103558221889311122"),
  z: 1
)

// MARK: - Protocol POE Tests

struct ProtocolPOETests {
  @Test func poeProveAndVerify() {
    let x = BigInt(128309138193)
    let prefix = BigInt(1902839132)

    let (inputs, proof) = poeProve(x: x, g: g, prefix: prefix)

    #expect(poeVerifyWithPrefix(inputs: inputs, proof: proof))
  }

  @Test func poeMultipleProofs() {
    // Test multiple different secrets
    let secrets = [BigInt(100), BigInt(999), BigInt(123456789)]

    for secret in secrets {
      let (inputs, proof) = poeProve(x: secret, g: g, prefix: BigInt(42))
      #expect(poeVerifyWithPrefix(inputs: inputs, proof: proof))
    }
  }
}

// MARK: - Protocol POE2 Tests

struct ProtocolPOE2Tests {
  @Test func poe2ProveAndVerify() {
    let x1 = BigInt(189798237)
    let x2 = BigInt(20392193)
    let prefix = BigInt(234829472983)

    let (inputs, proof) = poe2Prove(x1: x1, x2: x2, g1: g, g2: h, prefix: prefix)

    #expect(poe2VerifyWithPrefix(inputs: inputs, proof: proof))
  }

  @Test func poe2MultipleProofs() {
    // Test multiple different secret pairs
    let secretPairs: [(BigInt, BigInt)] = [
      (BigInt(100), BigInt(200)),
      (BigInt(999), BigInt(111)),
      (BigInt(123456), BigInt(654321))
    ]

    for (x1, x2) in secretPairs {
      let (inputs, proof) = poe2Prove(x1: x1, x2: x2, g1: g, g2: h, prefix: BigInt(999))
      #expect(poe2VerifyWithPrefix(inputs: inputs, proof: proof))
    }
  }
}

// MARK: - Protocol ElGamal Tests

struct ProtocolElGamalTests {
  @Test func elGamalProveAndVerify() {
    let message = BigInt(8312)
    let random = BigInt(109283921)
    let prefix = BigInt(1234)

    let (inputs, proof) = elGamalProve(
      message: message,
      random: random,
      g1: g,
      g2: h,
      prefix: prefix
    )

    #expect(elGamalVerifyWithPrefix(inputs: inputs, proof: proof))
  }

  @Test func elGamalZeroMessage() {
    let message = BigInt(0)
    let random = BigInt(999999)
    let prefix = BigInt(1234)

    let (inputs, proof) = elGamalProve(
      message: message,
      random: random,
      g1: g,
      g2: h,
      prefix: prefix
    )

    #expect(elGamalVerifyWithPrefix(inputs: inputs, proof: proof))
  }

  @Test func elGamalLargeValues() {
    // Test with larger values
    let message = BigInt("123456789012345678901234567890")
    let random = BigInt("987654321098765432109876543210")
    let prefix = BigInt(5678)

    let (inputs, proof) = elGamalProve(
      message: message,
      random: random,
      g1: g,
      g2: h,
      prefix: prefix
    )

    #expect(elGamalVerifyWithPrefix(inputs: inputs, proof: proof))
  }
}

// MARK: - Curve Arithmetic Tests

struct CurveArithmeticTests {
  @Test func generatorIsValid() {
    // Generator should not be identity
    #expect(!g.isIdentity)

    // Generator squared should not equal generator
    let g2 = g.double()
    #expect(!g.equals(g2))
  }

  @Test func pointAddition() {
    let p1 = g.multiply(BigInt(5))
    let p2 = g.multiply(BigInt(3))
    let sum = p1.add(p2)
    let expected = g.multiply(BigInt(8))

    #expect(sum.equals(expected))
  }

  @Test func pointDoubling() {
    let p = g.multiply(BigInt(7))
    let doubled = p.double()
    let expected = g.multiply(BigInt(14))

    #expect(doubled.equals(expected))
  }

  @Test func scalarMultiplication() {
    // Test that n*G + m*G == (n+m)*G
    let n = BigInt(123)
    let m = BigInt(456)

    let nG = g.multiply(n)
    let mG = g.multiply(m)
    let sum = nG.add(mG)

    let expected = g.multiply(n + m)

    #expect(sum.equals(expected))
  }

  @Test func affineConversion() {
    let point = g.multiply(BigInt(42))
    let affine = point.toAffine()
    let backToProjective = StarkCurve.fromAffine(affine)

    #expect(point.equals(backToProjective))
  }

  @Test func identityBehavior() {
    // Identity + P = P
    let p = g.multiply(BigInt(7))
    let result = ProjectivePoint.identity.add(p)
    #expect(result.equals(p))

    // P + Identity = P
    let result2 = p.add(ProjectivePoint.identity)
    #expect(result2.equals(p))
  }
}

// MARK: - Utility Function Tests

struct UtilityTests {
  @Test func generateRandomInRange() {
    // Generate multiple randoms and verify they're in range
    for _ in 0..<10 {
      let random = generateRandom()
      #expect(random >= 0)
      #expect(random < CURVE_ORDER)
      #expect(inCurveOrder(random))
    }
  }

  @Test func reduceModuloOrderTest() {
    // Test modulo reduction
    let large = CURVE_ORDER + BigInt(42)
    let reduced = SHE.reduceModuloOrder(large)
    #expect(reduced == BigInt(42))

    // Test already in range
    let small = BigInt(100)
    let reduced2 = SHE.reduceModuloOrder(small)
    #expect(reduced2 == small)
  }

  @Test func computeResponseCorrectness() {
    // s = k + x*c mod order
    let k = BigInt(100)
    let x = BigInt(50)
    let c = BigInt(3)

    let s = computeS(k: k, x: x, c: c)
    let expected = (k + x * c) % CURVE_ORDER

    #expect(s == expected)
  }
}

// MARK: - Integration Tests

struct IntegrationTests {
  @Test func endToEndElGamalEncryption() {
    // Simulate full encryption and proof flow
    let message = BigInt(42)
    let random = BigInt(987654)
    let prefix = BigInt(1111)

    // Prover encrypts and generates proof
    let (inputs, proof) = elGamalProve(
      message: message,
      random: random,
      g1: g,
      g2: h,
      prefix: prefix
    )

    // Verifier checks the proof
    let isValid = elGamalVerifyWithPrefix(inputs: inputs, proof: proof)
    #expect(isValid)

    // Verify ciphertext structure
    // L should be g1^b * g2^r
    let expectedL = g.multiply(message).add(h.multiplyUnsafe(random))
    #expect(inputs.L.equals(expectedL))

    // R should be g1^r
    let expectedR = g.multiplyUnsafe(random)
    #expect(inputs.R.equals(expectedR))
  }
}
