import Foundation
@preconcurrency import Starknet
import BigInt
@testable import Tongo

/// Helper functions for interacting with Tongo contracts on Starknet
/// These are test utilities for integration testing
enum TongoContractHelpers {

  // MARK: - Contract Reading

  /// Get the state of a Tongo account from the contract
  /// Calls: get_state(public_key) -> (balance, pending, audit, nonce, ae_balance, ae_audit_balance)
  static func getTongoAccountState(
    provider: StarknetProviderProtocol,
    contractAddress: Felt,
    publicKey: ProjectivePoint
  ) async throws -> (balance: CipherBalance, pending: CipherBalance, nonce: BigInt) {
    // Convert public key to felt for contract call
    let affine = publicKey.toAffine()
    let pubKeyFelt = Felt(affine.x)!

    // Call get_state(public_key)
    let call = StarknetCall(
      contractAddress: contractAddress,
      entrypoint: starknetSelector(from: "get_state"),
      calldata: [pubKeyFelt]
    )

    let response = try await provider.send(request: RequestBuilder.callContract(call, at: .tag(.latest)))

    // Parse response - this is a simplified version
    // Real implementation would need to parse the full struct
    // For now, we'll return mock data to demonstrate the pattern
    guard response.count >= 6 else {
      throw TongoError.invalidResponse
    }

    // Parse CipherBalance for balance (first 4 felts: L.x, L.y, R.x, R.y)
    let balanceL = try parsePoint(x: response[0], y: response[1])
    let balanceR = try parsePoint(x: response[2], y: response[3])
    let balance = CipherBalance(L: balanceL, R: balanceR)

    // Parse CipherBalance for pending
    let pendingL = try parsePoint(x: response[4], y: response[5])
    let pendingR = try parsePoint(x: response[6], y: response[7])
    let pending = CipherBalance(L: pendingL, R: pendingR)

    // Parse nonce (after balance and pending, likely around index 8+)
    let nonceFelt = response.count > 8 ? response[8] : .zero
    let nonce = feltToBigInt(nonceFelt)

    return (balance: balance, pending: pending, nonce: nonce)
  }

  // MARK: - Helper Functions

  private static func parsePoint(x: Felt, y: Felt) throws -> ProjectivePoint {
    let xBigInt = feltToBigInt(x)
    let yBigInt = feltToBigInt(y)

    // Create ProjectivePoint directly with z=1 (affine coordinates)
    return ProjectivePoint(x: xBigInt, y: yBigInt, z: 1)
  }

  private static func feltToBigInt(_ felt: Felt) -> BigInt {
    // Convert Felt to BigInt via hex string
    return BigInt(felt.toHex().replacingOccurrences(of: "0x", with: ""), radix: 16) ?? BigInt(0)
  }
}

/// Errors that can occur during Tongo contract interaction
enum TongoError: Error {
  case invalidResponse
  case contractCallFailed
  case invalidAddress
}
