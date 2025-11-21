import Testing
import Foundation
@preconcurrency import Starknet
@testable import WalletSDK

/// Test vectors from TypeScript implementation to ensure compatibility
struct TypeScriptVectorTests {

  // MARK: - Test Configuration

  /// Test mnemonic from TypeScript test suite
  static let testMnemonic = "habit hope tip crystal because grunt nation idea electric witness alert like"

  // MARK: - Starknet (Coin Type 9004) Tests

  @Test func starknet_spending_key_derivation() throws {
    let path = "m/44'/9004'/0'/0/0"
    let privateKey = try StarknetHD.starkPrivateKeyHex(
      mnemonic: Self.testMnemonic,
      path: path
    )

    let expected = "0x78936b8dc426c649fccf3a9a8022b9795bdcd558dfb83956d66a25ae76992df"
    #expect(privateKey.lowercased() == expected.lowercased())
  }

  @Test func starknet_spending_signer_creation() throws {
    // Verify we can create a valid signer from the derived key
    let path = "m/44'/9004'/0'/0/0"
    let signer = try StarknetHD.signer(
      mnemonic: Self.testMnemonic,
      path: path
    )

    // Verify the signer has a valid public key
    let publicKey = signer.publicKey
    #expect(publicKey != Felt.zero)
  }

  // MARK: - Tongo (Coin Type 5454) Tests

  @Test func tongo_spending_key_derivation() throws {
    let path = "m/44'/5454'/0'/0/0"
    let privateKey = try StarknetHD.starkPrivateKeyHex(
      mnemonic: Self.testMnemonic,
      path: path
    )

    let expected = "0x181c51e06caf24a03c8757ad3af64660fc71e32f9ee0187ca153bd32867c04e"
    #expect(privateKey.lowercased() == expected.lowercased())
  }

  @Test func tongo_spending_signer_creation() throws {
    // Verify we can create a valid signer from the derived Tongo key
    let path = "m/44'/5454'/0'/0/0"
    let signer = try StarknetHD.signer(
      mnemonic: Self.testMnemonic,
      path: path
    )

    // Verify the signer has a valid public key
    let publicKey = signer.publicKey
    #expect(publicKey != Felt.zero)
  }

  // MARK: - Coin Type Comparison Test

  @Test func different_coin_types_produce_different_keys() throws {
    let starknetPath = "m/44'/9004'/0'/0/0"
    let tongoPath = "m/44'/5454'/0'/0/0"

    let starknetKey = try StarknetHD.starkPrivateKeyHex(
      mnemonic: Self.testMnemonic,
      path: starknetPath
    )

    let tongoKey = try StarknetHD.starkPrivateKeyHex(
      mnemonic: Self.testMnemonic,
      path: tongoPath
    )

    print("=> Private Key Comparison:")
    print("   Starknet (9004): \(starknetKey)")
    print("   Tongo (5454):    \(tongoKey)")

    #expect(starknetKey != tongoKey)
  }

  // MARK: - Account Address Derivation Tests

  @Test func starknet_account_address_derivation_with_test_vector() throws {
    // OpenZeppelin account class hash from tongo-sepolia.test.ts
    let ozAccountClassHash = "0x05b4b537eaa2399e3aa99c4e2e0208ebd6c71bc1467938cd52c798c601e43564"

    guard let classHashFelt = Felt(fromHex: ozAccountClassHash) else {
      throw HDPathError.invalidFormat
    }

    // Derive Starknet key (coin type 9004)
    // This is the account contract key, NOT the Tongo virtual account key
    let starknetPath = "m/44'/9004'/0'/0/0"
    let signer = try StarknetHD.signer(
      mnemonic: Self.testMnemonic,
      path: starknetPath
    )

    // Configure account derivation with OZ class hash and salt 0
    let config = AccountDerivationConfig(
      classHash: classHashFelt,
      salt: .zero
    )

    // Derive account address
    let derivedInfo = AccountDerivation.deriveAccountAddress(
      from: signer,
      config: config
    )

    // Expected address - this is the account contract address derived from Starknet key (9004)
    // The Tongo keys (5454) are used for operations INSIDE the account, not for the account address itself
    let expectedAddress = "0x6df2d05138d501f6aafe03c1d95b9ff824e2d96821934cd3d8148801865fefe"

    print("\n=> Starknet Account Address Derivation (Test Vector):")
    print("   Public Key:       \(signer.publicKey.toHex())")
    print("   Class Hash:       \(ozAccountClassHash)")
    print("   Salt:             \(config.salt.toHex())")
    print("   Derived Address:  \(derivedInfo.address.toHex())")
    print("   Expected Address: \(expectedAddress)")

    // Verify the derived address matches the expected test vector
    #expect(derivedInfo.address.toHex().lowercased() == expectedAddress.lowercased())
  }

  @Test func tongo_virtual_account_key_derivation() throws {
    // Derive Tongo virtual account key (coin type 5454)
    // These keys are used for Tongo protocol operations, NOT for account contract address
    let tongoPath = "m/44'/5454'/0'/0/0"
    let tongoSigner = try StarknetHD.signer(
      mnemonic: Self.testMnemonic,
      path: tongoPath
    )

    // The Tongo public key is different from the Starknet account public key
    let starknetPath = "m/44'/9004'/0'/0/0"
    let starknetSigner = try StarknetHD.signer(
      mnemonic: Self.testMnemonic,
      path: starknetPath
    )

    print("\n=> Tongo Virtual Account Key:")
    print("   Tongo Public Key (5454):    \(tongoSigner.publicKey.toHex())")
    print("   Starknet Public Key (9004): \(starknetSigner.publicKey.toHex())")

    // Verify they're different
    #expect(tongoSigner.publicKey != starknetSigner.publicKey)
  }

  @Test func different_coin_types_produce_different_account_addresses() throws {
    let ozAccountClassHash = "0x05b4b537eaa2399e3aa99c4e2e0208ebd6c71bc1467938cd52c798c601e43564"

    guard let classHashFelt = Felt(fromHex: ozAccountClassHash) else {
      throw HDPathError.invalidFormat
    }

    let config = AccountDerivationConfig(
      classHash: classHashFelt,
      salt: .zero
    )

    // Derive Starknet account
    let starknetPath = "m/44'/9004'/0'/0/0"
    let starknetSigner = try StarknetHD.signer(
      mnemonic: Self.testMnemonic,
      path: starknetPath
    )
    let starknetDerivedInfo = AccountDerivation.deriveAccountAddress(
      from: starknetSigner,
      config: config
    )

    // Derive Tongo account
    let tongoPath = "m/44'/5454'/0'/0/0"
    let tongoSigner = try StarknetHD.signer(
      mnemonic: Self.testMnemonic,
      path: tongoPath
    )
    let tongoDerivedInfo = AccountDerivation.deriveAccountAddress(
      from: tongoSigner,
      config: config
    )

    print("\n=> Account Address Comparison:")
    print("   Starknet (9004): \(starknetDerivedInfo.address.toHex())")
    print("   Tongo (5454):    \(tongoDerivedInfo.address.toHex())")

    // Different coin types should produce different addresses
    #expect(starknetDerivedInfo.address != tongoDerivedInfo.address)
  }
}
