import Foundation
import Crypto
import BigInt

/// Grind an arbitrary 32-byte seed to a Stark-friendly private key:
/// rejection-sample SHA-256(keySeed || i) into [0, 2^256), take first < maxAllowed, then mod curve_order.
/// Mirrors common "grindKey" implementations used in StarkEx/Starknet tooling.
enum StarkGrind {
  // STARK curve order (0x0800000000000010ffffffffffffffffb781126dcae7b2321e66a241adc64d2f)
  private static let starkOrder = BigUInt("3618502788666131213697322783095070105526743751716087489154079457884512865583")

  /// keySeed: arbitrary 32 bytes (e.g. child secp256k1 private key). Returns 32-byte hex *without 0x*.
  static func grindToStarkKeyHex(_ keySeed: Data) -> String {
    // Rejection upper bound to avoid bias: 2^256 - (2^256 mod n)
    let two256 = BigUInt(1) << 256
    let maxAllowed = two256 - (two256 % starkOrder)

    var i: UInt8 = 0
    while true {
      var data = keySeed
      data.append(i)
      let digest = Data(SHA256.hash(data: data))
      let cand = BigUInt(digest)
      if cand < maxAllowed {
        let k = cand % starkOrder
        // Convert to hex string (no padding - matches reference implementation)
        return String(k, radix: 16)
      }
      i &+= 1
    }
  }
}
