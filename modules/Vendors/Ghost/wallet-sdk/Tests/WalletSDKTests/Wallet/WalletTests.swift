import Testing
import Foundation
@preconcurrency import Starknet
@testable import WalletSDK

struct WalletTests {
  @Test func basicSanityTest() async throws {
    // Basic sanity check
    #expect(true == true)
  }

  @Test func starknetNetworkConfiguration() async throws {
    // Test network configurations are set correctly
    let mainnet = StarknetNetwork.mainnet
    #expect(mainnet.name == "mainnet")
    #expect(mainnet.chainId == .main)

    let sepolia = StarknetNetwork.sepolia
    #expect(sepolia.name == "sepolia")
    #expect(sepolia.chainId == .sepolia)
  }

  @Test func customNetworkCreation() async throws {
    // Test custom network creation
    let customNetwork = StarknetNetwork(
      name: "custom",
      rpcURL: URL(string: "https://custom-rpc.example.com")!,
      chainId: .main
    )
    #expect(customNetwork.name == "custom")
    #expect(customNetwork.rpcURL.absoluteString == "https://custom-rpc.example.com")
  }

  @Test func starkAddressCreation() async throws {
    // Test address wrapper
    let testFelt = Felt(fromHex: "0x1234")!
    let address = StarkAddress(felt: testFelt)
    #expect(address.felt == testFelt)
  }

  @Test func starkAddressHashable() async throws {
    // Test that addresses can be used in Sets/Dictionaries
    let felt1 = Felt(fromHex: "0x1234")!
    let felt2 = Felt(fromHex: "0x1234")!
    let felt3 = Felt(fromHex: "0x5678")!

    let addr1 = StarkAddress(felt: felt1)
    let addr2 = StarkAddress(felt: felt2)
    let addr3 = StarkAddress(felt: felt3)

    #expect(addr1 == addr2)
    #expect(addr1 != addr3)

    let addressSet: Set<StarkAddress> = [addr1, addr2, addr3]
    #expect(addressSet.count == 2)
  }
}
