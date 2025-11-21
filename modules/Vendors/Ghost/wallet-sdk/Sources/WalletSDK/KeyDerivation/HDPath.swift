import Foundation

public enum HDPathError: Error {
  case invalidFormat
  case invalidIndex
}

/// Simple BIP-32/44 path parser. Supports ' and h for hardened.
public struct HDPath {
  public let indices: [UInt32]   // Already includes hardened bit when present.

  public init(_ path: String) throws {
    let trimmed = path.trimmingCharacters(in: .whitespacesAndNewlines)
    guard trimmed.hasPrefix("m") || trimmed.hasPrefix("M") else {
      throw HDPathError.invalidFormat
    }
    let parts = trimmed.split(separator: "/").map { String($0) }
    guard parts.count >= 1 else {
      throw HDPathError.invalidFormat
    }
    var idxs: [UInt32] = []
    for p in parts.dropFirst() {
      var hardened = false
      var raw = p
      if raw.hasSuffix("'") || raw.hasSuffix("h") || raw.hasSuffix("H") {
        hardened = true
        raw.removeLast()
      }
      guard let n = UInt32(raw) else {
        throw HDPathError.invalidIndex
      }
      let val = hardened ? (n | 0x8000_0000) : n
      idxs.append(val)
    }
    self.indices = idxs
  }
}
