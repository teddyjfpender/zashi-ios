import Foundation
import BigInt

// MARK: - Types

public struct PoeNInputs {
  public let y: ProjectivePoint
  public let generators: [ProjectivePoint]

  public init(y: ProjectivePoint, generators: [ProjectivePoint]) {
    self.y = y
    self.generators = generators
  }
}

public struct PoeNProof {
  public let A: ProjectivePoint
  public let c: BigInt
  public let ss: [BigInt]

  public init(A: ProjectivePoint, c: BigInt, ss: [BigInt]) {
    self.A = A
    self.c = c
    self.ss = ss
  }
}

public struct PoeNProofWithPrefix {
  public let A: ProjectivePoint
  public let prefix: BigInt
  public let ss: [BigInt]

  public init(A: ProjectivePoint, prefix: BigInt, ss: [BigInt]) {
    self.A = A
    self.prefix = prefix
    self.ss = ss
  }
}

// MARK: - Verification

/// Verifies a Proof of Exponents (PoeN) with explicit challenge.
/// - Parameters:
///   - inputs: The public inputs containing y and generators
///   - proof: The proof containing A, c, and ss
/// - Returns: True if the proof is valid, false otherwise
public func poeNVerify(inputs: PoeNInputs, proof: PoeNProof) -> Bool {
  return poeNVerifyInternal(
    y: inputs.y,
    generators: inputs.generators,
    A: proof.A,
    c: proof.c,
    ss: proof.ss
  )
}

/// Verifies a Proof of Exponents (PoeN) with challenge computed from prefix.
/// - Parameters:
///   - inputs: The public inputs containing y and generators
///   - proof: The proof containing A, prefix, and ss
/// - Returns: True if the proof is valid, false otherwise
public func poeNVerifyWithPrefix(inputs: PoeNInputs, proof: PoeNProofWithPrefix) -> Bool {
  let c = computeChallenge(prefix: proof.prefix, commitments: [proof.A])
  return poeNVerifyInternal(
    y: inputs.y,
    generators: inputs.generators,
    A: proof.A,
    c: c,
    ss: proof.ss
  )
}

/// Proof of Exponents: validate a proof of knowledge of the exponents `y = g_1^x_1 g_2^x_2 ... g_N^x_N`.
/// The sigma protocol runs as follows:
///
/// ```
///     P:  k_i <-- R          sends    A = g_1^k_1... g_i^k_i ... g_N^k_N
///     V:  c <-- R            sends    c
///     P:  s_i = k_i + c*x_i  sends    s_i
///     The verifier asserts:
///     - g_1^s_1...g_i^s_i... g_N^s_N == A * (y^c)
/// ```
///
/// notation: (P)rover (V)erifier (R)andom
///
/// EC_MUL: N+1;
/// EC_ADD: N
///
/// - Parameters:
///   - y: The public commitment (g_1^x_1 * g_2^x_2 * ... * g_N^x_N)
///   - generators: Array of generator points [g_1, g_2, ..., g_N]
///   - A: The commitment (g_1^k_1 * g_2^k_2 * ... * g_N^k_N)
///   - c: The challenge value
///   - ss: Array of response values [s_1, s_2, ..., s_N]
/// - Returns: True if the proof verification succeeds
/// - Throws: LengthMismatchError if generators and responses arrays have different lengths
public func poeNVerifyInternal(
  y: ProjectivePoint,
  generators: [ProjectivePoint],
  A: ProjectivePoint,
  c: BigInt,
  ss: [BigInt]
) -> Bool {
  guard generators.count == ss.count else {
    // In Swift, we return false instead of throwing for consistency
    return false
  }

  // Compute LHS: g_1^s_1 * g_2^s_2 * ... * g_N^s_N
  var lhs = ProjectivePoint.ZERO
  for i in 0..<generators.count {
    lhs = lhs.add(generators[i].multiply(ss[i]))
  }

  // Compute RHS: A * y^c
  let rhs = A.add(y.multiplyUnsafe(c))

  return lhs.equals(rhs)
}

// MARK: - Proving

/// Proof of Exponents: generates a proof of knowledge for the exponents `x_i` in `y = g_1^x_1 g_2^x_2 ... g_N^x_N`.
/// The sigma protocol (a generalization of Okamoto's) runs as follows:
///
/// ```
///     P:  k_i <-- R          sends    A = g_1^k_1... g_i^k_i ... g_N^k_N
///     V:  c <-- R            sends    c
///     P:  s_i = k_i + c*x_i  sends    s_i
///     The verifier asserts:
///     - g_1^s_1...g_i^s_i... g_N^s_N == A * (y^c)
/// ```
///
/// notation: (P)rover (V)erifier (R)andom
///
/// - Parameters:
///   - scalars: Array of secret exponents [x_1, x_2, ..., x_N]
///   - generators: Array of generator points [g_1, g_2, ..., g_N]
///   - prefix: Prefix for challenge computation
/// - Returns: The public inputs and generated proof
/// - Throws: LengthMismatchError if scalars and generators arrays have different lengths
public func poeNProve(
  scalars: [BigInt],
  generators: [ProjectivePoint],
  prefix: BigInt
) throws -> (inputs: PoeNInputs, proof: PoeNProofWithPrefix) {
  guard generators.count == scalars.count else {
    throw LengthMismatchError(
      expected: generators.count,
      actual: scalars.count,
      context: "generators and scalars"
    )
  }

  var ks: [BigInt] = []
  var y = ProjectivePoint.ZERO
  var A = ProjectivePoint.ZERO

  for i in 0..<generators.count {
    let g = generators[i]
    let k = generateRandom()

    y = y.add(g.multiply(scalars[i]))
    A = A.add(g.multiply(k))
    ks.append(k)
  }

  let inputs = PoeNInputs(y: y, generators: generators)

  let c = computeChallenge(prefix: prefix, commitments: [A])

  var ss: [BigInt] = []
  for i in 0..<generators.count {
    ss.append(computeS(k: ks[i], x: scalars[i], c: c))
  }

  let proof = PoeNProofWithPrefix(A: A, prefix: prefix, ss: ss)

  return (inputs, proof)
}
