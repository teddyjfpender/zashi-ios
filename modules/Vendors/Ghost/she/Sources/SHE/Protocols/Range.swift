import Foundation
import BigInt

// MARK: - Types

public struct RangeInputs {
  public let g1: ProjectivePoint
  public let g2: ProjectivePoint
  public let bitSize: Int
  public let commitments: [ProjectivePoint]

  public init(g1: ProjectivePoint, g2: ProjectivePoint, bitSize: Int, commitments: [ProjectivePoint]) {
    self.g1 = g1
    self.g2 = g2
    self.bitSize = bitSize
    self.commitments = commitments
  }
}

public struct RangeProof {
  public let proofs: [BitProofWithPrefix]

  public init(proofs: [BitProofWithPrefix]) {
    self.proofs = proofs
  }
}

// MARK: - Verification

/// Verify that a span of `V_i = g^b_i h^r_i` are encoding either `b=1` or `b=0` and that
/// those `b_i` are indeed the binary decomposition `b = sum_i b_i 2^i`. With the `b` that
/// is encoded in `V = g^b h^r`. (Note that `r = sum_i r_i 2^i`)
///
///
/// EC_MUL: bit_size * ( 4 + 1 ) (160 for u32);
/// EC_ADD: bit_size * ( 3 + 1 ) (128 for u32)
///
/// - Parameters:
///   - inputs: The range proof inputs containing g1, g2, bitSize, and commitments
///   - proof: The range proof containing bit proofs for each commitment
/// - Returns: Computed V if all bit proofs verify and commitments are consistent, nil otherwise
public func rangeVerify(inputs: RangeInputs, proof: RangeProof) -> ProjectivePoint? {
  let bitSize = inputs.bitSize
  let commitments = inputs.commitments
  let proofs = proof.proofs

  // Check lengths match
  guard commitments.count == bitSize && proofs.count == bitSize else {
    return nil
  }

  guard let initialPrefix = proofs.first?.prefix else {
    return nil
  }

  var vTotal = ProjectivePoint.ZERO

  for i in 0..<bitSize {
    let pow = BigInt(1) << i  // 2^i
    let V = commitments[i]
    let pi = proofs[i]

    // Check prefix increments correctly
    if pi.prefix != initialPrefix + BigInt(i) {
      return nil
    }

    // Verify the bit proof for this commitment
    let bitInputs = BitInputs(V: V, g1: inputs.g1, g2: inputs.g2)
    if !bitVerifyWithPrefix(inputs: bitInputs, proof: pi) {
      return nil
    }

    // Accumulate: V_total += V_i * 2^i
    vTotal = vTotal.add(V.multiply(pow))
  }

  return vTotal
}

// MARK: - Proving

/// Generates a range proof that a value b is within [0, 2^bitSize - 1].
/// Creates bit commitments for the binary decomposition of b and proves each bit is 0 or 1.
///
/// - Parameters:
///   - b: The value to prove is in range
///   - bitSize: The number of bits (range is [0, 2^bitSize - 1])
///   - g1: First generator point
///   - g2: Second generator point
///   - prefix: Prefix for challenge computation
/// - Returns: The inputs, proofs, and total randomness
/// - Throws: OutOfRangeError if b is not in the specified range
public func rangeProve(
  b: BigInt,
  bitSize: Int,
  g1: ProjectivePoint,
  g2: ProjectivePoint,
  initialPrefix: BigInt
) throws -> (inputs: RangeInputs, proofs: RangeProof, r: BigInt) {
  // Check b is in valid range
  let maxValue = (BigInt(1) << bitSize) - 1  // 2^bitSize - 1
  guard b >= 0 && b <= maxValue else {
    throw OutOfRangeError(
      "Value \(b) is not in range [0, \(maxValue)]",
      value: b.description,
      range: "[0, \(maxValue)]"
    )
  }

  // Convert b to binary representation (little-endian)
  var bBin: [Int] = []
  var bTemp = b
  for _ in 0..<bitSize {
    bBin.append(Int(bTemp & 1))
    bTemp >>= 1
  }

  var proofs: [BitProofWithPrefix] = []
  var commitments: [ProjectivePoint] = []
  var r = BigInt(0)

  for i in 0..<bitSize {
    let pow = BigInt(1) << i  // 2^i
    let rInner = generateRandom()
    let prefix = initialPrefix + BigInt(i)

    // Generate bit proof for this bit
    let (bitInputs, bitProof) = bitProve(
      bit: bBin[i],
      random: rInner,
      g1: g1,
      g2: g2,
      prefix: prefix
    )

    proofs.append(bitProof)
    commitments.append(bitInputs.V)

    // Accumulate randomness: r += r_i * 2^i
    r = (r + rInner * pow) % CURVE_ORDER
  }

  let inputs = RangeInputs(g1: g1, g2: g2, bitSize: bitSize, commitments: commitments)
  let rangeProof = RangeProof(proofs: proofs)

  return (inputs, rangeProof, r)
}
