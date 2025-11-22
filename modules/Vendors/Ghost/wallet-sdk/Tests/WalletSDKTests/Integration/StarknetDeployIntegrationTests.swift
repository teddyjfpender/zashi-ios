import XCTest
@testable import WalletSDK
@preconcurrency import Starknet
import BigInt

/// Live integration test for deploying an OZ account on Sepolia.
/// Requires network connectivity and STRK funds on the derived address for fees.
final class StarknetDeployIntegrationTests: XCTestCase {
  /// Set this to true to run live against Sepolia.
  private let runLive = ProcessInfo.processInfo.environment["TONGO_RUN_LIVE_TESTS"] == "1"

  /// Alchemy Sepolia RPC URL provided by user.
  private let sepoliaRpc = URL(string: "https://starknet-sepolia.g.alchemy.com/starknet/version/rpc/v0_9/B-Gw-B-hV805x00WY6hXRJc3OMqU-zxQ")!

  /// OZ class hash confirmed by user.
  private let ozClassHash = "0x05b4b537eaa2399e3aa99c4e2e0208ebd6c71bc1467938cd52c798c601e43564"

  /// User-provided mnemonic to derive the account.
  private let mnemonic = "fury luggage exchange awkward know mom bamboo hobby yard husband crater program fatigue umbrella faculty gather glide cancel lonely badge problem border fossil hello"

  private let derivationPath = "m/44'/9004'/0'/0/0"

  func testDeployOZAccountOnSepolia() async throws {
    guard runLive else {
      print("⏭️ Skipping live deploy test (set TONGO_RUN_LIVE_TESTS=1 to enable)")
      return
    }

    print("\n🌐 Using RPC: \(sepoliaRpc)")
    let provider = StarknetProvider(url: sepoliaRpc)

    // Derive signer and account data (reusing WalletSDK derivation)
    let privKeyHex = try StarknetHD.starkPrivateKeyHex(
      mnemonic: mnemonic,
      passphrase: "",
      path: derivationPath
    )
    let signer = try StarknetHD.signer(
      mnemonic: mnemonic,
      passphrase: "",
      path: derivationPath
    )
    guard let classHashFelt = Felt(fromHex: ozClassHash) else {
      XCTFail("Invalid class hash")
      return
    }
    let derived = AccountDerivation.deriveAccountAddress(
      from: signer,
      config: .init(classHash: classHashFelt, salt: .zero)
    )
    print("🔑 Address: \(derived.address.toHex())")
    print("🔑 Public key: \(signer.publicKey.toHex())")

    // If already deployed, bail out early
    if let nonce = try? await provider.send(request: RequestBuilder.getNonce(of: derived.address, at: .tag(.latest))) {
      print("ℹ️ Already deployed, nonce = \(nonce)")
      return
    }

    // Estimate fee: sign deploy for estimation, then estimateFee
    let feeParams = StarknetDeployAccountParamsV3(
      nonce: .zero,
      resourceBounds: .zero
    )
    let estimationTx = try signer.toAccount(address: derived.address, provider: provider).signDeployAccountV3(
      classHash: derived.classHash,
      calldata: derived.constructorCalldata,
      salt: derived.salt,
      params: feeParams,
      forFeeEstimation: true
    )
    let feeEstimates = try await provider.send(
      request: RequestBuilder.estimateFee(
        for: [estimationTx],
        at: .tag(.latest),
        simulationFlags: []
      )
    )
    guard let feeEstimate = feeEstimates.first else {
      XCTFail("No fee estimate")
      return
    }
    let resourceBounds = feeEstimate.toResourceBounds()
    print("💰 Estimated fee overall: \(feeEstimate.overallFee)")

    // Sign final deploy tx
    let deployTx = try signer.toAccount(address: derived.address, provider: provider).signDeployAccountV3(
      classHash: derived.classHash,
      calldata: derived.constructorCalldata,
      salt: derived.salt,
      resourceBounds: resourceBounds
    )

    // Submit
    let response: StarknetDeployAccountResponse = try await provider.send(
      request: RequestBuilder.addDeployAccountTransaction(deployTx)
    )
    print("🚀 Deploy tx hash: \(response.transactionHash.toHex())")
  }
}

private extension StarkCurveSigner {
  func toAccount(address: Felt, provider: StarknetProviderProtocol) -> StarknetAccount {
    StarknetAccount(
      address: address,
      signer: self,
      provider: provider,
      chainId: .sepolia,
      cairoVersion: .one
    )
  }
}
