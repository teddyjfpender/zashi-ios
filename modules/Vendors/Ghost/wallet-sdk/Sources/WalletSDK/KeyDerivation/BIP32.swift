import Foundation
import Crypto
import BigInt
import K1

enum BIP32Error: Error {
  case invalidKey
  case invalidChild
}

/// Minimal BIP-32 (secp256k1) for deriving private child keys; supports hardened & non-hardened.
struct HDKey {
  var priv: Data   // 32 bytes
  var chain: Data  // 32 bytes

  /// Master key from seed: I = HMAC-SHA512(key: "Bitcoin seed", data: seed)
  static func master(fromSeed seed: Data) -> HDKey {
    let I = HMAC<SHA512>.authenticationCode(for: seed, using: .init(data: Data("Bitcoin seed".utf8)))
    let IL = Data(I.prefix(32))
    let IR = Data(I.suffix(32))
    return HDKey(priv: IL, chain: IR)
  }

  /// Derive child at index (with hardened bit = 0x80000000).
  func derive(_ index: UInt32) throws -> HDKey {
    let hardened = (index & 0x8000_0000) != 0
    let data: Data
    if hardened {
      data = Data([0x00]) + priv + withUInt32BE(index)
    } else {
      // serP(point(k_par)) compressed
      let pk = try K1.ECDSA.PrivateKey(rawRepresentation: priv)
      let pub = pk.publicKey.compressedRepresentation     // 33 bytes (02/03 + X)
      data = pub + withUInt32BE(index)
    }
    let I = HMAC<SHA512>.authenticationCode(for: data, using: .init(data: chain))
    let IL = BigUInt(Data(I.prefix(32)))
    let IR = Data(I.suffix(32))
    // child k = (IL + k_par) mod n
    let n = SECP256K1.n
    let kpar = BigUInt(priv)
    let childK = (IL + kpar) % n
    let child = childK.toData().leftPadded(to: 32)
    return HDKey(priv: child, chain: IR)
  }

  /// Derive along full path (e.g., m/44'/9004'/0'/0/0).
  func derive(path: HDPath) throws -> HDKey {
    var node = self
    for i in path.indices {
      node = try node.derive(i)
    }
    return node
  }
}

// secp256k1 order (n)
private enum SECP256K1 {
  static let n = BigUInt("FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFEBAAEDCE6AF48A03BBFD25E8CD0364141", radix: 16)!
}

private func withUInt32BE(_ x: UInt32) -> Data {
  var be = x.bigEndian
  return Data(bytes: &be, count: 4)
}
