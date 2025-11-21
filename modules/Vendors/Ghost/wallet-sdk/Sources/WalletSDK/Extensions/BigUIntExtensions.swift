import Foundation
import BigInt

extension BigUInt {
  func toData() -> Data {
    let bytes = self.serialize()
    return Data(bytes)
  }
}
