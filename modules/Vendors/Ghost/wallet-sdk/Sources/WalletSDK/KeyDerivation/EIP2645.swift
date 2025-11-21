import Foundation
import Crypto
import BigInt

/// Build EIP-2645 path segments for StarkEx-style derivation:
/// m / 2645' / layer' / application' / ethAddrLo' / ethAddrHi' / index
/// layer'  = sha256(layer) & ((1<<31)-1), etc.
public enum EIP2645 {
  public static func path(layer: String, application: String, ethAddressHex: String, index: UInt32) -> String {
    let l = u31(SHA256.hash(data: Data(layer.utf8)))
    let a = u31(SHA256.hash(data: Data(application.utf8)))
    let (lo, hi) = splitEth(ethAddressHex)
    return "m/2645'/\(l)'/\(a)'/\(lo)'/\(hi)'/\(index)"
  }

  private static func u31(_ d: SHA256.Digest) -> UInt32 {
    // take lowest 31 bits of first 4 bytes big-endian
    let bytes = Data(d)
    guard bytes.count >= 4 else { return 0 }
    let be = bytes[0..<4].reduce(UInt32(0)) { ($0 << 8) | UInt32($1) }
    return be & 0x7FFF_FFFF
  }

  private static func splitEth(_ hex: String) -> (UInt32, UInt32) {
    // parse 160-bit address; take 31 LSB & next 31 bits per EIP-2645 text.
    let clean = hex.lowercased().replacingOccurrences(of: "0x", with: "")
    let v = BigUInt(clean, radix: 16) ?? .zero
    let mask31 = (BigUInt(1) << 31) - 1
    let lo = UInt32((v & mask31).words.first ?? 0)
    let hi = UInt32(((v >> 31) & mask31).words.first ?? 0)
    return (lo, hi)
  }
}
