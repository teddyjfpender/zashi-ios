import Foundation
@preconcurrency import Starknet

/// A type-safe wrapper around a Starknet address (Felt).
public struct StarkAddress: Hashable, Codable {
  public let felt: Felt

  public init(felt: Felt) {
    self.felt = felt
  }
}
