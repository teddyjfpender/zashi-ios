import Foundation
@preconcurrency import Starknet

public final class StarknetWallet {
  public let provider: StarknetProviderProtocol
  public let account: StarknetAccount

  public init(privateKeyHex: String, accountAddressHex: String, network: StarknetNetwork) throws {
    self.provider = StarknetProvider(url: network.rpcURL)
    let signer = StarkCurveSigner(privateKey: Felt(fromHex: privateKeyHex)!)!
    self.account = StarknetAccount(
      address: Felt(fromHex: accountAddressHex)!,
      signer: signer,
      provider: provider,
      chainId: network.chainId,
      cairoVersion: .one
    )
  }

  public func strkBalance(user: StarkAddress) async throws -> Felt {
    let strk = Felt(fromHex: "0x04718f5a0fc34cc1af16a1cdee98ffb20c31f5cd61d6ab07201858f4287c938d")!
    let call = StarknetCall(
      contractAddress: strk,
      entrypoint: starknetSelector(from: "balanceOf"),
      calldata: [user.felt]
    )

    let result = try await provider.send(request: RequestBuilder.callContract(call, at: .tag(.latest)))
    return result.first ?? Felt.zero
  }

  public func transferSTRK(to: StarkAddress, amount: Felt) async throws -> Felt {
    let strk = Felt(fromHex: "0x04718f5a0fc34cc1af16a1cdee98ffb20c31f5cd61d6ab07201858f4287c938d")!
    let call = StarknetCall(
      contractAddress: strk,
      entrypoint: starknetSelector(from: "transfer"),
      calldata: [to.felt, amount, Felt.zero]
    )

    let response = try await provider.send(request: account.executeV3(calls: [call]))
    return response.transactionHash
  }
}
