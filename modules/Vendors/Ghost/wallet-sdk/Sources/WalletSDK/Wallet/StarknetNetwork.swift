import Foundation
@preconcurrency import Starknet

/// Represents a Starknet network configuration with RPC endpoint and chain ID.
public struct StarknetNetwork {
  public let name: String
  public let rpcURL: URL
  public let chainId: StarknetChainId

  public init(name: String, rpcURL: URL, chainId: StarknetChainId) {
    self.name = name
    self.rpcURL = rpcURL
    self.chainId = chainId
  }

  /// Starknet Mainnet configuration
  public static let mainnet = Self(
    name: "mainnet",
    rpcURL: URL(string: "https://starknet-mainnet.public.blastapi.io/rpc/v0_7")!,
    chainId: .main
  )

  /// Starknet Sepolia Testnet configuration
  public static let sepolia = Self(
    name: "sepolia",
    rpcURL: URL(string: "https://starknet-sepolia.public.blastapi.io/rpc/v0_7")!,
    chainId: .sepolia
  )
}
