// packages/testing/Sources/Testing/Testing.swift
import Foundation
@preconcurrency import Starknet

/// Devnet configuration and utilities for integration testing
public struct DevnetConfig: Sendable {
  public let rpcURL: URL
  public let port: Int

  public init(port: Int = 5050) {
    self.port = port
    self.rpcURL = URL(string: "http://127.0.0.1:\(port)/rpc")!
  }

  public static let `default` = DevnetConfig()
}

/// Test fixtures for devnet accounts
public struct DevnetAccount: Sendable {
  public let address: String
  public let privateKey: String

  public init(address: String, privateKey: String) {
    self.address = address
    self.privateKey = privateKey
  }

  /// Predeployed account with seed 0
  public static let predeployed = DevnetAccount(
    address: "0x64b48806902a367c8598f4f95c305e8c1a1acba5f082d294a43793113115691",
    privateKey: "0x71d7bb07b9a64f6f78ac4c816aff4da9"
  )
}

/// Utilities for devnet-backed testing
public enum DevnetUtilities {
  /// Check if devnet is running
  public static func isDevnetRunning(config: DevnetConfig = .default) async -> Bool {
    do {
      let provider = StarknetProvider(url: config.rpcURL)
      _ = try await provider.send(request: RequestBuilder.getChainId())
      return true
    } catch {
      return false
    }
  }
}
