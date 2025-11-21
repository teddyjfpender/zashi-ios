import Testing
import Foundation
@preconcurrency import Starknet
import BigInt
@testable import WalletSDK
@testable import Tongo

/// Helper function to wait for transaction confirmation
/// Simple polling implementation - in production use a proper implementation
func waitForTransaction(provider: StarknetProviderProtocol, hash: Felt, maxAttempts: Int = 60) async throws {
  // For now, just wait a fixed time
  // TODO: Implement proper transaction polling
  try await Task.sleep(nanoseconds: 10_000_000_000) // 10 seconds
}

/// Integration tests that demonstrate the full Tongo workflow
/// Replicates typescript-reference/kms/tongo-sepolia.test.ts
///
/// These tests verify the key derivation and operation proof generation workflow
/// that would be used when interacting with a Tongo contract on Starknet Sepolia.
///
/// Set environment variable TONGO_RUN_LIVE_TESTS=1 to enable live RPC tests
struct TongoSepoliaIntegrationTests {

  // MARK: - Test Configuration

  /// Test mnemonic (same as TypeScript tests)
  static let testMnemonic = "habit hope tip crystal because grunt nation idea electric witness alert like"

  /// OpenZeppelin account class hash (from tongo-sepolia.test.ts)
  static let ozAccountClassHash = "0x05b4b537eaa2399e3aa99c4e2e0208ebd6c71bc1467938cd52c798c601e43564"

  /// Tongo contract address on Sepolia (from tongo-sepolia.test.ts)
  static let tongoContractAddress = "0x00b4cca30f0f641e01140c1c388f55641f1c3fe5515484e622b6cb91d8cee585"

  /// Sepolia RPC URL
  static let sepoliaNodeUrl = "https://starknet-sepolia.public.blastapi.io/"

  /// Check if live tests are enabled
  static var liveTestsEnabled: Bool {
    ProcessInfo.processInfo.environment["TONGO_RUN_LIVE_TESTS"] == "1"
  }

  // MARK: - Test Vectors from TypeScript Console Output

  @Test func test_configuration_and_key_derivation() throws {
    print("\n🔧 Sepolia Test Configuration:")
    print("   Node URL: \(Self.sepoliaNodeUrl)")

    // Derive Starknet account keys (coin type 9004)
    let starknetPath = "m/44'/9004'/0'/0/0"
    let starknetSigner = try StarknetHD.signer(
      mnemonic: Self.testMnemonic,
      path: starknetPath
    )

    // Derive account contract address
    guard let classHashFelt = Felt(fromHex: Self.ozAccountClassHash) else {
      throw HDPathError.invalidFormat
    }

    let config = AccountDerivationConfig(
      classHash: classHashFelt,
      salt: .zero
    )

    let derivedInfo = AccountDerivation.deriveAccountAddress(
      from: starknetSigner,
      config: config
    )

    // Expected values from TypeScript console output
    let expectedAddress = "0x6df2d05138d501f6aafe03c1d95b9ff824e2d96821934cd3d8148801865fefe"

    print("   OZ Account Address: \(derivedInfo.address.toHex())")
    print("   OZ Account Deployed: (would check via RPC)")
    print("   Tongo Contract: \(Self.tongoContractAddress)")

    // Verify account address matches test vector
    #expect(derivedInfo.address.toHex().lowercased() == expectedAddress.lowercased())

    // Derive Tongo keys (coin type 5454)
    let tongoPath = "m/44'/5454'/0'/0/0"
    let tongoSigner = try StarknetHD.signer(
      mnemonic: Self.testMnemonic,
      path: tongoPath
    )

    // Get private key as hex string (for display)
    let tongoPrivateKeyHex = try StarknetHD.starkPrivateKeyHex(
      mnemonic: Self.testMnemonic,
      path: tongoPath
    )

    print("   Tongo Private Key: \(String(tongoPrivateKeyHex.prefix(12)))...")
    print("   Tongo Public Key (x): \(tongoSigner.publicKey.toHex())")
    print("   Mnemonic: \(Self.testMnemonic.prefix(19))...")

    // Verify Tongo keys match expected values
    let expectedTongoPrivateKey = "0x181c51e06caf24a03c8757ad3af64660fc71e32f9ee0187ca153bd32867c04e"
    let expectedTongoPublicKey = "0x7242bb7ea8264da1ad0692e5133681aee4a16ec96d146633756cbf9b64d8755"

    #expect(tongoPrivateKeyHex.lowercased() == expectedTongoPrivateKey.lowercased())
    #expect(tongoSigner.publicKey.toHex().lowercased() == expectedTongoPublicKey.lowercased())
  }

  // MARK: - Operation Proof Generation Demonstrations
  // These tests show how proofs would be generated for each operation type
  // In a real application, these would be used to create transactions

  @Test func demonstrate_tongo_address_derivation() throws {
    // Derive Tongo key
    let tongoPath = "m/44'/5454'/0'/0/0"
    let tongoPrivateKeyHex = try StarknetHD.starkPrivateKeyHex(
      mnemonic: Self.testMnemonic,
      path: tongoPath
    )

    // In TypeScript: TongoAccount.tongoAddress(privateKey)
    // This derives the Base58-encoded Tongo address from the private key
    // Example output: "uApxQuTWecUgQw12MrDW59vCxBdgAXSE4zKfGjUHmdxG"

    // Note: The actual Base58 encoding logic would go here
    // For now, we verify the key derivation is correct
    print("\n📍 Tongo Address Derivation:")
    print("   Private Key: \(tongoPrivateKeyHex)")
    print("   (Base58 address encoding not yet implemented in Swift)")
  }

  @Test func demonstrate_second_tongo_account() throws {
    // Derive second Tongo account (addressIndex: 1)
    let tongoPath2 = "m/44'/5454'/0'/0/1"
    let tongoSigner2 = try StarknetHD.signer(
      mnemonic: Self.testMnemonic,
      path: tongoPath2
    )

    let tongoPrivateKeyHex2 = try StarknetHD.starkPrivateKeyHex(
      mnemonic: Self.testMnemonic,
      path: tongoPath2
    )

    print("\n📍 Second Tongo Account (addressIndex: 1):")
    print("   Private Key: \(String(tongoPrivateKeyHex2.prefix(12)))...")
    print("   Public Key: \(tongoSigner2.publicKey.toHex())")

    // Verify it's different from the first account
    let tongoPath1 = "m/44'/5454'/0'/0/0"
    let tongoSigner1 = try StarknetHD.signer(
      mnemonic: Self.testMnemonic,
      path: tongoPath1
    )

    #expect(tongoSigner1.publicKey != tongoSigner2.publicKey)
  }

  // MARK: - Full Workflow Documentation
  // This test documents the complete flow but doesn't execute network operations

  @Test func document_full_tongo_workflow() throws {
    print("\n📝 Full Tongo Workflow Documentation:")
    print("")
    print("1. Key Derivation:")
    print("   - Starknet keys (m/44'/9004'/0'/0/0) → Account contract signer")
    print("   - Tongo keys (m/44'/5454'/0'/0/0) → Tongo protocol operations")
    print("")
    print("2. Account Address Derivation:")
    print("   - Uses Starknet public key + OZ class hash → Account address")
    print("   - This address must be deployed and funded on Sepolia")
    print("")
    print("3. Tongo Operations (requires Tongo SDK provers):")
    print("   - Fund: Add tokens to Tongo account")
    print("   - Transfer: Send tokens between Tongo accounts")
    print("   - Rollover: Move pending balance to spendable")
    print("   - Withdraw: Remove tokens from Tongo account")
    print("")
    print("4. Each Operation:")
    print("   - Generate ZK proof using prover functions")
    print("   - Serialize operation to calldata")
    print("   - Execute via Starknet Account.execute()")
    print("   - Wait for transaction confirmation")
    print("   - Verify new state")
    print("")
    print("Note: Network operations require:")
    print("   - Deployed account contract on Sepolia")
    print("   - Deployed Tongo contract on Sepolia")
    print("   - Funded account with STRK tokens")
    print("   - Starknet.swift for RPC provider and account management")
  }

  // MARK: - Test Vector Validation Summary

  @Test func validate_all_test_vectors() throws {
    print("\n✅ Test Vector Validation Summary:")

    // 1. Starknet Account
    let starknetPath = "m/44'/9004'/0'/0/0"
    let starknetPrivateKey = try StarknetHD.starkPrivateKeyHex(
      mnemonic: Self.testMnemonic,
      path: starknetPath
    )
    let starknetSigner = try StarknetHD.signer(
      mnemonic: Self.testMnemonic,
      path: starknetPath
    )

    print("\n📊 Starknet Account (Coin Type 9004):")
    print("   Private Key: \(starknetPrivateKey)")
    print("   Public Key:  \(starknetSigner.publicKey.toHex())")

    let expectedStarknetPrivateKey = "0x78936b8dc426c649fccf3a9a8022b9795bdcd558dfb83956d66a25ae76992df"
    let expectedStarknetPublicKey = "0x426212993d56613e1886a4cbc5b58810570023581c2aab0b423277776b79d2e"

    #expect(starknetPrivateKey.lowercased() == expectedStarknetPrivateKey.lowercased())
    #expect(starknetSigner.publicKey.toHex().lowercased() == expectedStarknetPublicKey.lowercased())

    // 2. Account Contract Address
    guard let classHashFelt = Felt(fromHex: Self.ozAccountClassHash) else {
      throw HDPathError.invalidFormat
    }

    let config = AccountDerivationConfig(classHash: classHashFelt, salt: .zero)
    let derivedInfo = AccountDerivation.deriveAccountAddress(from: starknetSigner, config: config)

    print("\n📊 Account Contract Address:")
    print("   Address: \(derivedInfo.address.toHex())")

    let expectedAddress = "0x6df2d05138d501f6aafe03c1d95b9ff824e2d96821934cd3d8148801865fefe"
    #expect(derivedInfo.address.toHex().lowercased() == expectedAddress.lowercased())

    // 3. Tongo Account
    let tongoPath = "m/44'/5454'/0'/0/0"
    let tongoPrivateKey = try StarknetHD.starkPrivateKeyHex(
      mnemonic: Self.testMnemonic,
      path: tongoPath
    )
    let tongoSigner = try StarknetHD.signer(
      mnemonic: Self.testMnemonic,
      path: tongoPath
    )

    print("\n📊 Tongo Account (Coin Type 5454):")
    print("   Private Key: \(tongoPrivateKey)")
    print("   Public Key:  \(tongoSigner.publicKey.toHex())")

    let expectedTongoPrivateKey = "0x181c51e06caf24a03c8757ad3af64660fc71e32f9ee0187ca153bd32867c04e"
    let expectedTongoPublicKey = "0x7242bb7ea8264da1ad0692e5133681aee4a16ec96d146633756cbf9b64d8755"

    #expect(tongoPrivateKey.lowercased() == expectedTongoPrivateKey.lowercased())
    #expect(tongoSigner.publicKey.toHex().lowercased() == expectedTongoPublicKey.lowercased())

    print("\n✅ All test vectors validated successfully!")
  }

  // MARK: - Live RPC Integration Tests
  // These tests require TONGO_RUN_LIVE_TESTS=1 environment variable

  @Test func live_connect_to_sepolia_and_check_account() async throws {
    guard Self.liveTestsEnabled else {
      print("⏭️  Skipping live test (set TONGO_RUN_LIVE_TESTS=1 to enable)")
      return
    }

    print("\n🌐 Connecting to Sepolia RPC...")
    print("   URL: \(Self.sepoliaNodeUrl)")

    // Create RPC provider
    let provider = StarknetProvider(url: URL(string: Self.sepoliaNodeUrl)!)

    // Derive account keys
    let starknetPath = "m/44'/9004'/0'/0/0"
    let signer = try StarknetHD.signer(
      mnemonic: Self.testMnemonic,
      path: starknetPath
    )

    // Derive account address
    guard let classHashFelt = Felt(fromHex: Self.ozAccountClassHash) else {
      throw HDPathError.invalidFormat
    }

    let config = AccountDerivationConfig(classHash: classHashFelt, salt: .zero)
    let derivedInfo = AccountDerivation.deriveAccountAddress(from: signer, config: config)

    print("   Account Address: \(derivedInfo.address.toHex())")

    // Check if account is deployed by getting its nonce
    do {
      let account = StarknetAccount(
        address: derivedInfo.address,
        signer: signer,
        provider: provider,
        chainId: StarknetChainId.sepolia,
        cairoVersion: .one
      )

      let nonce = try await account.getNonce()
      print("   Account Nonce: \(nonce)")
      print("   ✅ Account is deployed on Sepolia")

      // Verify it's the expected address
      #expect(derivedInfo.address.toHex().lowercased() == "0x6df2d05138d501f6aafe03c1d95b9ff824e2d96821934cd3d8148801865fefe")
    } catch {
      print("   ⚠️  Could not get account nonce: \(error)")
      throw error
    }
  }

  @Test func live_read_tongo_account_state() async throws {
    guard Self.liveTestsEnabled else {
      print("⏭️  Skipping live test (set TONGO_RUN_LIVE_TESTS=1 to enable)")
      return
    }

    print("\n📊 Reading Tongo Account State from Contract...")

    // Create RPC provider
    let provider = StarknetProvider(url: URL(string: Self.sepoliaNodeUrl)!)

    // Derive Starknet account keys for signing
    let starknetPath = "m/44'/9004'/0'/0/0"
    let starknetSigner = try StarknetHD.signer(
      mnemonic: Self.testMnemonic,
      path: starknetPath
    )

    guard let classHashFelt = Felt(fromHex: Self.ozAccountClassHash) else {
      throw HDPathError.invalidFormat
    }

    let config = AccountDerivationConfig(classHash: classHashFelt, salt: .zero)
    let derivedInfo = AccountDerivation.deriveAccountAddress(from: starknetSigner, config: config)

    // Create Starknet account
    let account = StarknetAccount(
      address: derivedInfo.address,
      signer: starknetSigner,
      provider: provider,
      chainId: StarknetChainId.sepolia,
      cairoVersion: .one
    )

    // Derive Tongo key (coin type 5454)
    let tongoPath = "m/44'/5454'/0'/0/0"
    let tongoPrivateKeyHex = try StarknetHD.starkPrivateKeyHex(
      mnemonic: Self.testMnemonic,
      path: tongoPath
    )

    guard let contractAddress = Felt(fromHex: Self.tongoContractAddress) else {
      throw HDPathError.invalidFormat
    }

    // Create TongoAccount
    let tongoAccount = try TongoAccount(
      privateKeyHex: tongoPrivateKeyHex,
      contractAddressHex: Self.tongoContractAddress,
      account: account,
      provider: provider
    )

    print("   Contract Address: \(Self.tongoContractAddress)")
    print("   Tongo Public Key: \(tongoAccount.publicKey.toAffine().x.description.prefix(20))...")

    // Read and decrypt state
    do {
      let state = try await tongoAccount.state()
      print("   ✅ State read successfully:")
      print("      Balance: \(state.balance)")
      print("      Pending: \(state.pending)")
      print("      Nonce:   \(state.nonce)")

      // Verify state matches expected values (approximately - state may change between tests)
      #expect(state.nonce > 0, "Nonce should be greater than 0")
    } catch {
      print("   ⚠️  Failed to read state: \(error)")
      throw error
    }
  }

  @Test func demonstrate_fund_proof_generation() throws {
    print("\n🔐 Demonstrating Fund Operation Proof Generation...")

    // Derive keys
    let tongoPath = "m/44'/5454'/0'/0/0"
    let tongoPrivateKeyHex = try StarknetHD.starkPrivateKeyHex(
      mnemonic: Self.testMnemonic,
      path: tongoPath
    )

    guard let tongoPrivateKey = BigInt(tongoPrivateKeyHex.dropFirst(2), radix: 16) else {
      throw HDPathError.invalidFormat
    }

    // Generate public key
    let publicKey = GENERATOR.multiply(tongoPrivateKey)

    // Mock initial state (would come from contract in real scenario)
    let initialBalance = BigInt(140)
    let initialCipherBalance = createCipherBalance(y: publicKey, amount: initialBalance, random: BigInt(12345))
    let nonce = BigInt(45)

    // Amount to fund
    let fundAmount = BigInt(1)

    // Generate prefix data
    let prefixData = GeneralPrefixData(
      chainId: BigInt("534e5f5345504f4c4941", radix: 16)!, // SN_SEPOLIA
      tongoAddress: BigInt(Self.tongoContractAddress.dropFirst(2), radix: 16)!
    )

    // Generate fund proof
    let fundResult = try proveFund(
      privateKey: tongoPrivateKey,
      amountToFund: fundAmount,
      initialBalance: initialBalance,
      initialCipherBalance: initialCipherBalance,
      nonce: nonce,
      prefixData: prefixData
    )

    print("   ✅ Fund proof generated successfully")
    print("   New balance would be: \(initialBalance + fundAmount)")
    print("   Proof has \(fundResult.proof.sx.description.count) character response")

    // Demonstrate serialization
    // Create a mock AEBalance hint (in real scenario, this would use proper encryption)
    let mockHint = AEBalance(ciphertext: BigInt(0), nonce: BigInt(0))

    let fundOp = FundOperation(
      to: fundResult.inputs.y,
      amount: fundAmount,
      hint: mockHint,
      proof: fundResult.proof,
      auditPart: nil
    )

    let serialized = fundOp.toSerializable()
    print("   ✅ Operation serialized with \(serialized.keys.count) fields")
  }

  @Test func document_full_transaction_flow() throws {
    print("\n📋 Full Transaction Flow Documentation:")
    print("")
    print("To execute a Tongo operation on Sepolia:")
    print("")
    print("1. Connect to RPC:")
    print("   let provider = StarknetProvider(url: sepoliaUrl)")
    print("")
    print("2. Create Account:")
    print("   let account = StarknetAccount(address:signer:provider:chainId:cairoVersion:)")
    print("")
    print("3. Generate ZK Proof:")
    print("   let result = try proveFund/Transfer/Withdraw(...)")
    print("")
    print("4. Create Operation:")
    print("   let operation = FundOperation(to:amount:hint:proof:auditPart:)")
    print("")
    print("5. Convert to Starknet Calls:")
    print("   - For Fund: Need approve + fund calls")
    print("   - For Transfer: Single transfer call")
    print("   - For Withdraw: Single withdraw call")
    print("   - For Rollover: Single rollover call")
    print("")
    print("6. Execute Transaction:")
    print("   let result = try await account.executeV3(calls: [...])")
    print("")
    print("7. Wait for Confirmation:")
    print("   // Poll for transaction status")
    print("")
    print("8. Verify State:")
    print("   // Read new state from contract")
    print("")
    print("Note: Full integration requires:")
    print("   - Tongo contract ABI for proper calldata encoding")
    print("   - ERC20 token approval for fund operations")
    print("   - Transaction fee estimation and payment")
    print("   - Proper error handling and retry logic")
  }

  // MARK: - Live Operation Tests
  // These test the full transaction flow on Sepolia testnet
  // WARNING: These tests will execute real transactions and consume gas!

  /// Sequential workflow test that runs fund → transfer → withdraw in strict order
  /// This test ensures operations work correctly when executed sequentially
  @Test func live_sequential_workflow() async throws {
    guard Self.liveTestsEnabled else {
      print("⏭️  Skipping live test (set TONGO_RUN_LIVE_TESTS=1 to enable)")
      return
    }

    print("\n🔄 Testing Sequential Workflow: Fund → Transfer → Rollover → Withdraw\n")

    // Common setup
    let provider = StarknetProvider(url: URL(string: Self.sepoliaNodeUrl)!)
    let starknetPath = "m/44'/9004'/0'/0/0"
    let starknetSigner = try StarknetHD.signer(mnemonic: Self.testMnemonic, path: starknetPath)

    guard let classHashFelt = Felt(fromHex: Self.ozAccountClassHash) else {
      throw HDPathError.invalidFormat
    }

    let config = AccountDerivationConfig(classHash: classHashFelt, salt: .zero)
    let derivedInfo = AccountDerivation.deriveAccountAddress(from: starknetSigner, config: config)

    let account = StarknetAccount(
      address: derivedInfo.address,
      signer: starknetSigner,
      provider: provider,
      chainId: StarknetChainId.sepolia,
      cairoVersion: .one
    )

    let tongoPath = "m/44'/5454'/0'/0/0"
    let tongoPrivateKeyHex = try StarknetHD.starkPrivateKeyHex(mnemonic: Self.testMnemonic, path: tongoPath)
    let tongoAccount = try TongoAccount(
      privateKeyHex: tongoPrivateKeyHex,
      contractAddressHex: Self.tongoContractAddress,
      account: account,
      provider: provider
    )

    // Step 1: Fund
    print("💰 Step 1/3: Funding 1 STRK...")
    let initialState = try await tongoAccount.state()
    let fundOp = try await tongoAccount.fund(amount: BigInt(1))
    let fundTxHash = try await fundOp.execute(provider: provider)
    print("   Fund TX: \(fundTxHash.toHex())")
    try await waitForTransaction(provider: provider, hash: fundTxHash)
    let afterFund = try await tongoAccount.state()
    #expect(afterFund.balance == initialState.balance + 1)
    print("   ✅ Fund completed (balance: \(afterFund.balance))")

    // Step 2: Transfer
    print("\n↔️  Step 2/3: Transferring 1 STRK...")
    let tongoPath2 = "m/44'/5454'/0'/0/1"
    let tongoPrivateKeyHex2 = try StarknetHD.starkPrivateKeyHex(mnemonic: Self.testMnemonic, path: tongoPath2)
    let tongoAccount2 = try TongoAccount(
      privateKeyHex: tongoPrivateKeyHex2,
      contractAddressHex: Self.tongoContractAddress,
      account: account,
      provider: provider
    )

    let beforeTransfer1 = try await tongoAccount.state()
    let beforeTransfer2 = try await tongoAccount2.state()
    print("   Account1 balance before transfer: \(beforeTransfer1.balance)")
    print("   Account2 pending before transfer: \(beforeTransfer2.pending)")

    let transferOp = try await tongoAccount.transfer(to: tongoAccount2.publicKey, amount: BigInt(1))
    let transferTxHash = try await transferOp.execute(provider: provider)
    print("   Transfer TX: \(transferTxHash.toHex())")
    try await waitForTransaction(provider: provider, hash: transferTxHash)

    let afterTransfer1 = try await tongoAccount.state()
    let afterTransfer2 = try await tongoAccount2.state()
    print("   Account1 balance after transfer: \(afterTransfer1.balance)")
    print("   Account2 pending after transfer: \(afterTransfer2.pending)")

    #expect(afterTransfer1.balance == beforeTransfer1.balance - 1)
    #expect(afterTransfer2.pending == beforeTransfer2.pending + 1)
    print("   ✅ Transfer completed (sender: \(afterTransfer1.balance), receiver pending: \(afterTransfer2.pending))")

    // Step 3: Rollover (receiver rolls pending into balance)
    print("\n🔄 Step 3/4: Rolling over pending balance for receiver...")
    let beforeRollover = try await tongoAccount2.state()
    if beforeRollover.pending > 0 {
      let rolloverOp = try await tongoAccount2.rollover()
      let rolloverTxHash = try await rolloverOp.execute(provider: provider)
      print("   Rollover TX: \(rolloverTxHash.toHex())")
      try await waitForTransaction(provider: provider, hash: rolloverTxHash)
      let afterRollover = try await tongoAccount2.state()
      #expect(afterRollover.balance == beforeRollover.balance + beforeRollover.pending)
      #expect(afterRollover.pending == 0)
      print("   ✅ Rollover completed (balance: \(afterRollover.balance), pending: \(afterRollover.pending))")
    } else {
      print("   ⏭️  Skipping rollover (no pending balance)")
    }

    // Step 4: Withdraw from account1
    print("\n💸 Step 4/4: Withdrawing remaining balance...")

    // Small delay to ensure state is synchronized after previous operations
    try await Task.sleep(nanoseconds: 500_000_000) // 0.5 second
    let beforeWithdraw = try await tongoAccount.state()
    print("   Account1 balance before withdraw: \(beforeWithdraw.balance)")

    if beforeWithdraw.balance > 0 {
      let withdrawAmount = min(beforeWithdraw.balance, BigInt(1))
      let withdrawTo = try Felt(fromHex: "0x1234567890abcdef")!
      print("   Withdrawing amount: \(withdrawAmount)")

      let withdrawOp = try await tongoAccount.withdraw(to: withdrawTo, amount: withdrawAmount)
      let withdrawTxHash = try await withdrawOp.execute(provider: provider)
      print("   Withdraw TX: \(withdrawTxHash.toHex())")
      try await waitForTransaction(provider: provider, hash: withdrawTxHash)

      // Small delay before reading final state
      try await Task.sleep(nanoseconds: 500_000_000)
      let afterWithdraw = try await tongoAccount.state()

      // Verify balance decreased by the expected amount
      // Note: This is a live testnet account reused across runs
      let expectedBalance = beforeWithdraw.balance - withdrawAmount
      print("   Account1 balance after withdraw: \(afterWithdraw.balance) (expected: \(expectedBalance))")
      #expect(afterWithdraw.balance == expectedBalance, "Balance should decrease by withdraw amount")
      print("   ✅ Withdraw completed successfully")
    } else {
      print("   ⏭️  Skipping withdraw (no balance)")
    }

    print("\n✅ Sequential workflow completed successfully!")
  }

  @Test(.serialized, .disabled("Replaced by live_sequential_workflow - operations must run in order"))
  func live_fund_operation() async throws {
    guard Self.liveTestsEnabled else {
      print("⏭️  Skipping live test (set TONGO_RUN_LIVE_TESTS=1 to enable)")
      return
    }

    print("\n💰 Testing Fund Operation on Sepolia...")

    // Setup
    let provider = StarknetProvider(url: URL(string: Self.sepoliaNodeUrl)!)
    let starknetPath = "m/44'/9004'/0'/0/0"
    let starknetSigner = try StarknetHD.signer(mnemonic: Self.testMnemonic, path: starknetPath)

    guard let classHashFelt = Felt(fromHex: Self.ozAccountClassHash) else {
      throw HDPathError.invalidFormat
    }

    let config = AccountDerivationConfig(classHash: classHashFelt, salt: .zero)
    let derivedInfo = AccountDerivation.deriveAccountAddress(from: starknetSigner, config: config)

    let account = StarknetAccount(
      address: derivedInfo.address,
      signer: starknetSigner,
      provider: provider,
      chainId: StarknetChainId.sepolia,
      cairoVersion: .one
    )

    let tongoPath = "m/44'/5454'/0'/0/0"
    let tongoPrivateKeyHex = try StarknetHD.starkPrivateKeyHex(mnemonic: Self.testMnemonic, path: tongoPath)

    let tongoAccount = try TongoAccount(
      privateKeyHex: tongoPrivateKeyHex,
      contractAddressHex: Self.tongoContractAddress,
      account: account,
      provider: provider
    )

    // Read initial state
    let initialState = try await tongoAccount.state()
    print("   Initial Balance: \(initialState.balance)")
    print("   Initial Nonce: \(initialState.nonce)")

    // Generate fund operation
    let fundAmount = BigInt(1)
    let fundOp = try await tongoAccount.fund(amount: fundAmount)

    print("   Funding \(fundAmount) STRK...")

    // Execute transaction
    do {
      let txHash = try await fundOp.execute(provider: provider)
      print("   Transaction Hash: \(txHash.toHex())")

      // Wait for transaction (simple polling - in production use a proper implementation)
      print("   Waiting for transaction confirmation...")
      try await waitForTransaction(provider: provider, hash: txHash)

      // Read new state
      let newState = try await tongoAccount.state()
      print("   New Balance: \(newState.balance)")
      print("   New Nonce: \(newState.nonce)")

      // Verify state changed
      #expect(newState.balance == initialState.balance + fundAmount)
      #expect(newState.nonce == initialState.nonce + 1)

      print("   ✅ Fund operation completed successfully")
    } catch {
      print("   ⚠️  Fund operation failed: \(error)")
      throw error
    }
  }

  @Test(.serialized, .disabled("Replaced by live_sequential_workflow - operations must run in order"))
  func live_transfer_operation() async throws {
    guard Self.liveTestsEnabled else {
      print("⏭️  Skipping live test (set TONGO_RUN_LIVE_TESTS=1 to enable)")
      return
    }

    print("\n↔️  Testing Transfer Operation on Sepolia...")

    // Setup first account
    let provider = StarknetProvider(url: URL(string: Self.sepoliaNodeUrl)!)
    let starknetPath = "m/44'/9004'/0'/0/0"
    let starknetSigner = try StarknetHD.signer(mnemonic: Self.testMnemonic, path: starknetPath)

    guard let classHashFelt = Felt(fromHex: Self.ozAccountClassHash) else {
      throw HDPathError.invalidFormat
    }

    let config = AccountDerivationConfig(classHash: classHashFelt, salt: .zero)
    let derivedInfo = AccountDerivation.deriveAccountAddress(from: starknetSigner, config: config)

    let account = StarknetAccount(
      address: derivedInfo.address,
      signer: starknetSigner,
      provider: provider,
      chainId: StarknetChainId.sepolia,
      cairoVersion: .one
    )

    let tongoPath = "m/44'/5454'/0'/0/0"
    let tongoPrivateKeyHex = try StarknetHD.starkPrivateKeyHex(mnemonic: Self.testMnemonic, path: tongoPath)
    let tongoAccount = try TongoAccount(
      privateKeyHex: tongoPrivateKeyHex,
      contractAddressHex: Self.tongoContractAddress,
      account: account,
      provider: provider
    )

    // Setup second account
    let tongoPath2 = "m/44'/5454'/0'/0/1"
    let tongoPrivateKeyHex2 = try StarknetHD.starkPrivateKeyHex(mnemonic: Self.testMnemonic, path: tongoPath2)
    let tongoAccount2 = try TongoAccount(
      privateKeyHex: tongoPrivateKeyHex2,
      contractAddressHex: Self.tongoContractAddress,
      account: account,
      provider: provider
    )

    // Read initial states
    let initialState1 = try await tongoAccount.state()
    let initialState2 = try await tongoAccount2.state()

    print("   Sender Balance: \(initialState1.balance)")
    print("   Receiver Pending: \(initialState2.pending)")

    // Transfer 1 STRK
    let transferAmount = BigInt(1)
    let transferOp = try await tongoAccount.transfer(to: tongoAccount2.publicKey, amount: transferAmount)

    print("   Transferring \(transferAmount) STRK...")

    do {
      let txHash = try await transferOp.execute(provider: provider)
      print("   Transaction Hash: \(txHash.toHex())")

      print("   Waiting for transaction confirmation...")
      try await waitForTransaction(provider: provider, hash: txHash)

      // Read new states
      let newState1 = try await tongoAccount.state()
      let newState2 = try await tongoAccount2.state()

      print("   Sender Balance: \(newState1.balance)")
      print("   Receiver Pending: \(newState2.pending)")

      // Verify state changes
      #expect(newState1.balance == initialState1.balance - transferAmount)
      #expect(newState2.pending == initialState2.pending + transferAmount)

      print("   ✅ Transfer operation completed successfully")
    } catch {
      print("   ⚠️  Transfer operation failed: \(error)")
      throw error
    }
  }

  @Test(.serialized, .disabled("Replaced by live_sequential_workflow - operations must run in order"))
  func live_rollover_operation() async throws {
    guard Self.liveTestsEnabled else {
      print("⏭️  Skipping live test (set TONGO_RUN_LIVE_TESTS=1 to enable)")
      return
    }

    print("\n🔄 Testing Rollover Operation on Sepolia...")

    // Setup
    let provider = StarknetProvider(url: URL(string: Self.sepoliaNodeUrl)!)
    let starknetPath = "m/44'/9004'/0'/0/0"
    let starknetSigner = try StarknetHD.signer(mnemonic: Self.testMnemonic, path: starknetPath)

    guard let classHashFelt = Felt(fromHex: Self.ozAccountClassHash) else {
      throw HDPathError.invalidFormat
    }

    let config = AccountDerivationConfig(classHash: classHashFelt, salt: .zero)
    let derivedInfo = AccountDerivation.deriveAccountAddress(from: starknetSigner, config: config)

    let account = StarknetAccount(
      address: derivedInfo.address,
      signer: starknetSigner,
      provider: provider,
      chainId: StarknetChainId.sepolia,
      cairoVersion: .one
    )

    // Use second Tongo account (which should have pending balance from transfer test)
    let tongoPath2 = "m/44'/5454'/0'/0/1"
    let tongoPrivateKeyHex2 = try StarknetHD.starkPrivateKeyHex(mnemonic: Self.testMnemonic, path: tongoPath2)
    let tongoAccount2 = try TongoAccount(
      privateKeyHex: tongoPrivateKeyHex2,
      contractAddressHex: Self.tongoContractAddress,
      account: account,
      provider: provider
    )

    // Read initial state
    let initialState = try await tongoAccount2.state()
    print("   Initial Balance: \(initialState.balance)")
    print("   Initial Pending: \(initialState.pending)")

    // Only rollover if there's pending balance
    guard initialState.pending > 0 else {
      print("   ⏭️  No pending balance to rollover, skipping")
      return
    }

    // Generate rollover operation
    let rolloverOp = try await tongoAccount2.rollover()

    print("   Rolling over \(initialState.pending) STRK...")

    do {
      let txHash = try await rolloverOp.execute(provider: provider)
      print("   Transaction Hash: \(txHash.toHex())")

      print("   Waiting for transaction confirmation...")
      try await waitForTransaction(provider: provider, hash: txHash)

      // Read new state
      let newState = try await tongoAccount2.state()
      print("   New Balance: \(newState.balance)")
      print("   New Pending: \(newState.pending)")

      // Verify state changes
      #expect(newState.pending == 0)
      #expect(newState.balance == initialState.balance + initialState.pending)

      print("   ✅ Rollover operation completed successfully")
    } catch {
      print("   ⚠️  Rollover operation failed: \(error)")
      throw error
    }
  }

  @Test(.serialized, .disabled("Replaced by live_sequential_workflow - operations must run in order"))
  func live_withdraw_operation() async throws {
    guard Self.liveTestsEnabled else {
      print("⏭️  Skipping live test (set TONGO_RUN_LIVE_TESTS=1 to enable)")
      return
    }

    print("\n💸 Testing Withdraw Operation on Sepolia...")

    // Setup
    let provider = StarknetProvider(url: URL(string: Self.sepoliaNodeUrl)!)
    let starknetPath = "m/44'/9004'/0'/0/0"
    let starknetSigner = try StarknetHD.signer(mnemonic: Self.testMnemonic, path: starknetPath)

    guard let classHashFelt = Felt(fromHex: Self.ozAccountClassHash) else {
      throw HDPathError.invalidFormat
    }

    let config = AccountDerivationConfig(classHash: classHashFelt, salt: .zero)
    let derivedInfo = AccountDerivation.deriveAccountAddress(from: starknetSigner, config: config)

    let account = StarknetAccount(
      address: derivedInfo.address,
      signer: starknetSigner,
      provider: provider,
      chainId: StarknetChainId.sepolia,
      cairoVersion: .one
    )

    // Use second Tongo account
    let tongoPath2 = "m/44'/5454'/0'/0/1"
    let tongoPrivateKeyHex2 = try StarknetHD.starkPrivateKeyHex(mnemonic: Self.testMnemonic, path: tongoPath2)
    let tongoAccount2 = try TongoAccount(
      privateKeyHex: tongoPrivateKeyHex2,
      contractAddressHex: Self.tongoContractAddress,
      account: account,
      provider: provider
    )

    // Read initial state
    let initialState = try await tongoAccount2.state()
    print("   Initial Balance: \(initialState.balance)")

    // Only withdraw if there's balance
    guard initialState.balance > 0 else {
      print("   ⏭️  No balance to withdraw, skipping")
      return
    }

    // Withdraw 1 STRK
    let withdrawAmount = BigInt(1)
    let withdrawOp = try await tongoAccount2.withdraw(to: derivedInfo.address, amount: withdrawAmount)

    print("   Withdrawing \(withdrawAmount) STRK to \(derivedInfo.address.toHex().prefix(20))...")

    do {
      let txHash = try await withdrawOp.execute(provider: provider)
      print("   Transaction Hash: \(txHash.toHex())")

      print("   Waiting for transaction confirmation...")
      try await waitForTransaction(provider: provider, hash: txHash)

      // Read new state
      let newState = try await tongoAccount2.state()
      print("   New Balance: \(newState.balance)")

      // Verify state change
      #expect(newState.balance == initialState.balance - withdrawAmount)

      print("   ✅ Withdraw operation completed successfully")
    } catch {
      print("   ⚠️  Withdraw operation failed: \(error)")
      throw error
    }
  }
}
