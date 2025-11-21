import Foundation
import Crypto

enum BIP39 {
  /// BIP-39 seed derivation with PBKDF2-HMAC-SHA512 (2048 rounds).
  static func seed(mnemonic: String, passphrase: String = "") -> Data {
    // NFKD per spec
    let m = mnemonic.decomposedStringWithCompatibilityMapping
    let p = passphrase.decomposedStringWithCompatibilityMapping
    let password = Data(m.utf8)
    let salt = Data(("mnemonic" + p).utf8)
    return pbkdf2sha512(password: password, salt: salt, iterations: 2048, dkLen: 64)
  }

  private static func pbkdf2sha512(password: Data, salt: Data, iterations: Int, dkLen: Int) -> Data {
    // Generic PBKDF2 per RFC 2898 using HMAC<SHA512>
    let hashLen = 64
    let blocks = Int(ceil(Double(dkLen) / Double(hashLen)))
    var derived = Data()
    for i in 1...blocks {
      var u = HMAC<SHA512>.authenticationCode(for: salt + withInt(i), using: .init(data: password))
      var t = Data(u)
      for _ in 1..<iterations {
        u = HMAC<SHA512>.authenticationCode(for: Data(u), using: .init(data: password))
        t = xor(t, Data(u))
      }
      derived.append(t)
    }
    return derived.prefix(dkLen)
  }

  private static func withInt(_ i: Int) -> Data {
    var be = UInt32(i).bigEndian
    return Data(bytes: &be, count: 4)
  }

  private static func xor(_ a: Data, _ b: Data) -> Data {
    precondition(a.count == b.count)
    return Data(zip(a, b).map { $0 ^ $1 })
  }
}
