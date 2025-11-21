import Foundation

extension Data {
  func leftPadded(to len: Int) -> Data {
    if count >= len { return self }
    return Data(repeating: 0, count: len - count) + self
  }
}
