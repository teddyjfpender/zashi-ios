import Foundation
@preconcurrency import Starknet
import BigInt
import Tongo

/// Errors for Tongo account operations
enum TongoError: Error {
  case invalidResponse
  case invalidPoint
  case operationFailed(String)
}

/// String padding extension
extension String {
  func leftPadding(toLength: Int, withPad character: Character) -> String {
    let newLength = self.count
    if newLength < toLength {
      return String(repeatElement(character, count: toLength - newLength)) + self
    } else {
      return self
    }
  }
}

/// Swift implementation of TongoAccount from TypeScript SDK
/// Provides high-level interface for interacting with Tongo contracts
/// Reference: typescript-reference/tongo-sdk/src/account.ts
public class TongoAccount {

  // MARK: - Properties

  /// Tongo private key (NOT the Starknet account key)
  public let privateKey: BigInt

  /// Tongo public key (derived from privateKey)
  public let publicKey: ProjectivePoint

  /// Tongo contract address on Starknet
  public let contractAddress: Felt

  /// Starknet account (for signing transactions)
  public let account: StarknetAccount

  /// Provider for RPC calls (stored separately since account.provider is private)
  public let provider: StarknetProviderProtocol

  // MARK: - Initialization

  /// Initialize TongoAccount
  /// - Parameters:
  ///   - privateKey: Tongo private key (coin type 5454)
  ///   - contractAddress: Tongo contract address
  ///   - account: Starknet account for signing transactions
  ///   - provider: Starknet provider for RPC calls
  public init(privateKey: BigInt, contractAddress: Felt, account: StarknetAccount, provider: StarknetProviderProtocol) {
    self.privateKey = privateKey
    self.publicKey = GENERATOR.multiply(privateKey)
    self.contractAddress = contractAddress
    self.account = account
    self.provider = provider
  }

  /// Convenience initializer from hex strings
  public convenience init(
    privateKeyHex: String,
    contractAddressHex: String,
    account: StarknetAccount,
    provider: StarknetProviderProtocol
  ) throws {
    guard let privateKey = BigInt(privateKeyHex.dropFirst(2), radix: 16) else {
      throw HDPathError.invalidFormat
    }
    guard let contractAddress = Felt(fromHex: contractAddressHex) else {
      throw HDPathError.invalidFormat
    }
    self.init(privateKey: privateKey, contractAddress: contractAddress, account: account, provider: provider)
  }

  // MARK: - State Reading

  /// Decrypted state from Tongo contract
  public struct DecryptedState {
    public let balance: BigInt
    public let pending: BigInt
    public let nonce: BigInt

    public init(balance: BigInt, pending: BigInt, nonce: BigInt) {
      self.balance = balance
      self.pending = pending
      self.nonce = nonce
    }
  }

  /// Raw state with cipher balances from contract
  public struct RawState {
    public let balance: CipherBalance
    public let pending: CipherBalance
    public let nonce: BigInt
    public let decryptedBalance: BigInt
    public let decryptedPending: BigInt

    public init(balance: CipherBalance, pending: CipherBalance, nonce: BigInt, decryptedBalance: BigInt, decryptedPending: BigInt) {
      self.balance = balance
      self.pending = pending
      self.nonce = nonce
      self.decryptedBalance = decryptedBalance
      self.decryptedPending = decryptedPending
    }
  }

  /// Read raw account state including cipher balances from contract
  /// Reference: typescript-reference/tongo-sdk/src/account/account.ts:98-101
  public func rawState() async throws -> RawState {
    // Convert public key to contract format (PubKey struct with x, y)
    let affine = publicKey.toAffine()
    let pubKeyX = Felt(affine.x)!
    let pubKeyY = Felt(affine.y)!

    // Call get_state(y) on the contract
    let call = StarknetCall(
      contractAddress: contractAddress,
      entrypoint: starknetSelector(from: "get_state"),
      calldata: [pubKeyX, pubKeyY]  // PubKey struct: {x, y}
    )

    let response = try await provider.send(request: RequestBuilder.callContract(call, at: .tag(.latest)))

    guard response.count >= 9 else {
      throw TongoError.invalidResponse
    }

    // Parse balance CipherBalance (4 felts)
    let balanceL = try parsePoint(x: response[0], y: response[1])
    let balanceR = try parsePoint(x: response[2], y: response[3])
    let balanceCipher = CipherBalance(L: balanceL, R: balanceR)

    // Parse pending CipherBalance (4 felts)
    let pendingL = try parsePoint(x: response[4], y: response[5])
    let pendingR = try parsePoint(x: response[6], y: response[7])
    let pendingCipher = CipherBalance(L: pendingL, R: pendingR)

    // Parse nonce
    let nonceFelt = response[8]
    let nonce = feltToBigInt(nonceFelt)

    // Decrypt balances using private key
    let decryptedBalance = try decipherCipherBalance(
      privateKey: privateKey,
      L: balanceL,
      R: balanceR
    )

    let decryptedPending = try decipherCipherBalance(
      privateKey: privateKey,
      L: pendingL,
      R: pendingR
    )

    return RawState(
      balance: balanceCipher,
      pending: pendingCipher,
      nonce: nonce,
      decryptedBalance: decryptedBalance,
      decryptedPending: decryptedPending
    )
  }

  /// Read and decrypt account state from contract
  /// Calls get_state(y: PubKey) and decrypts the result
  public func state() async throws -> DecryptedState {
    let raw = try await rawState()
    return DecryptedState(
      balance: raw.decryptedBalance,
      pending: raw.decryptedPending,
      nonce: raw.nonce
    )
  }

  /// Read the conversion rate from the Tongo contract
  /// Returns the rate where: ERC20_amount = Tongo_amount * rate
  public func rate() async throws -> BigInt {
    // Call get_rate() on the contract
    let call = StarknetCall(
      contractAddress: contractAddress,
      entrypoint: starknetSelector(from: "get_rate"),
      calldata: []
    )

    let response = try await provider.send(request: RequestBuilder.callContract(call, at: .tag(.latest)))

    // Response is u256 (low, high)
    guard response.count >= 2 else {
      throw TongoError.invalidResponse
    }

    // Convert u256 to BigInt
    let low = feltToBigInt(response[0])
    let high = feltToBigInt(response[1])
    return low + (high << 128)
  }

  /// Read the auditor public key from the Tongo contract
  /// Returns nil if no auditor is configured, otherwise returns the auditor's public key
  public func auditorKey() async throws -> ProjectivePoint? {
    // Call auditor_key() on the contract
    let call = StarknetCall(
      contractAddress: contractAddress,
      entrypoint: starknetSelector(from: "auditor_key"),
      calldata: []
    )

    let response = try await provider.send(request: RequestBuilder.callContract(call, at: .tag(.latest)))

    // Response is Option<PubKey>
    // If Some: [0, x, y]
    // If None: [1]
    guard response.count >= 1 else {
      throw TongoError.invalidResponse
    }

    let variant = feltToBigInt(response[0])
    if variant == 0 {
      // Option::Some
      guard response.count >= 3 else {
        throw TongoError.invalidResponse
      }
      return try parsePoint(x: response[1], y: response[2])
    } else {
      // Option::None
      return nil
    }
  }

  // MARK: - Operations

  /// Generate Fund operation
  /// Deposits ERC20 tokens into confidential balance
  /// Reference: typescript-reference/tongo-sdk/src/account/account.ts:159-187
  public func fund(amount: BigInt) async throws -> FundOperationWrapper {
    // Read raw state to get current cipher balance
    let rawState = try await self.rawState()
    let rate = try await self.rate()

    print("📊 Initial State Debug:")
    print("   Decrypted Balance: \(rawState.decryptedBalance)")
    print("   Stored Cipher L: x=\(rawState.balance.L.toAffine().x), y=\(rawState.balance.L.toAffine().y)")
    print("   Stored Cipher R: x=\(rawState.balance.R.toAffine().x), y=\(rawState.balance.R.toAffine().y)")
    print("   Nonce: \(rawState.nonce)")

    // Generate prefix data
    let prefixData = GeneralPrefixData(
      chainId: BigInt("534e5f5345504f4c4941", radix: 16)!, // SN_SEPOLIA
      tongoAddress: BigInt(contractAddress.toHex().dropFirst(2), radix: 16)!
    )

    // Generate proof using actual stored cipher balance from contract
    // Reference: typescript-reference/tongo-sdk/src/account/account.ts:171-178
    let fundResult = try proveFund(
      privateKey: privateKey,
      amountToFund: amount,
      initialBalance: rawState.decryptedBalance,
      initialCipherBalance: rawState.balance,  // Use actual stored cipher balance
      nonce: rawState.nonce,
      prefixData: prefixData
    )

    // Create hint (encrypted new balance for user)
    let newBalance = rawState.decryptedBalance + amount
    let hint = try createAEBalanceHint(balance: newBalance, nonce: rawState.nonce + 1)

    // Generate audit proof if auditor exists
    // Reference: typescript-reference/tongo-sdk/src/account/account.ts:175-191
    let auditPart: Audit? = try await {
      guard let auditorPubKey = try await auditorKey() else {
        return nil
      }

      print("📊 Audit Debug:")
      print("   New Balance Amount: \(newBalance)")
      print("   New Balance Cipher L: x=\(fundResult.newBalance.L.toAffine().x), y=\(fundResult.newBalance.L.toAffine().y)")
      print("   New Balance Cipher R: x=\(fundResult.newBalance.R.toAffine().x), y=\(fundResult.newBalance.R.toAffine().y)")
      print("   Auditor PubKey: x=\(auditorPubKey.toAffine().x), y=\(auditorPubKey.toAffine().y)")

      // Use the newBalance from fundResult as the storedCipherBalance
      // This is the cipher that will be stored in the contract after the fund operation
      // The contract computes: old_balance + createCipherBalance(y, amount, 'fund')
      // which equals fundResult.newBalance
      let auditResult = try proveAudit(
        privateKey: privateKey,
        initialBalance: newBalance,  // The new balance amount
        initialCipherBalance: fundResult.newBalance,  // The cipher that will be stored
        auditorPubKey: auditorPubKey
      )

      // Create AE hint for auditor (for the new balance)
      let auditHint = try createAEBalanceHintForAuditor(
        balance: newBalance,
        nonce: rawState.nonce + 1,
        auditorPubKey: auditorPubKey
      )

      return Audit(
        auditedBalance: auditResult.inputs.auditedBalance,
        hint: auditHint,
        proof: auditResult.proof
      )
    }()

    // Create operation
    let operation = FundOperation(
      to: fundResult.inputs.y,
      amount: amount,
      hint: hint,
      proof: fundResult.proof,
      auditPart: auditPart
    )

    return FundOperationWrapper(operation: operation, account: account, contractAddress: contractAddress, rate: rate)
  }

  /// Generate Transfer operation
  /// Transfers confidential balance between Tongo accounts
  /// Reference: typescript-reference/tongo-sdk/src/account/account.ts:189-238
  public func transfer(to: ProjectivePoint, amount: BigInt) async throws -> TransferOperationWrapper {
    // Read raw state first; auditor key fetched later (sequential to avoid Swift 6 sendable issues)
    let rawState = try await self.rawState()

    let prefixData = GeneralPrefixData(
      chainId: BigInt("534e5f5345504f4c4941", radix: 16)!,
      tongoAddress: BigInt(contractAddress.toHex().dropFirst(2), radix: 16)!
    )

    // Generate proof using actual stored cipher balance from contract
    // Reference: typescript-reference/tongo-sdk/src/account/account.ts:208-217
    // Contract currently expects 32-bit range proofs; using 32 for compatibility
    let bitSize = 32
    let transferResult = try proveTransfer(
      privateKey: privateKey,
      to: to,
      initialBalance: rawState.decryptedBalance,
      amountToTransfer: amount,
      initialCipherBalance: rawState.balance,  // Use actual stored cipher balance
      nonce: rawState.nonce,
      bitSize: bitSize,
      prefixData: prefixData
    )

    let newBalanceSender = rawState.decryptedBalance - amount
    let hintSender = try createAEBalanceHint(balance: newBalanceSender, nonce: rawState.nonce + 1)
    let hintReceiver = try createAEBalanceHint(balance: amount, nonce: rawState.nonce + 1)

    // Generate audit proofs if auditor exists
    // Reference: typescript-reference/tongo-sdk/src/account/account.ts:222-224
    let auditorPubKey = try await self.auditorKey()

    var auditPart: Audit? = nil
    var auditPartTransfer: Audit? = nil

    if let auditorPubKey {
      let auditResult = try proveAudit(
        privateKey: privateKey,
        initialBalance: newBalanceSender,
        initialCipherBalance: transferResult.newBalance,
        auditorPubKey: auditorPubKey
      )
      let auditHint = try createAEBalanceHintForAuditor(
        balance: newBalanceSender,
        nonce: rawState.nonce + 1,
        auditorPubKey: auditorPubKey
      )
      auditPart = Audit(
        auditedBalance: auditResult.inputs.auditedBalance,
        hint: auditHint,
        proof: auditResult.proof
      )

      let auditResultTransfer = try proveAudit(
        privateKey: privateKey,
        initialBalance: amount,
        initialCipherBalance: transferResult.inputs.transferBalanceSelf,
        auditorPubKey: auditorPubKey
      )
      let auditHintTransfer = try createAEBalanceHintForAuditor(
        balance: amount,
        nonce: rawState.nonce + 1,
        auditorPubKey: auditorPubKey
      )
      auditPartTransfer = Audit(
        auditedBalance: auditResultTransfer.inputs.auditedBalance,
        hint: auditHintTransfer,
        proof: auditResultTransfer.proof
      )
    }

    let operation = TransferOperation(
      from: transferResult.inputs.from,
      to: transferResult.inputs.to,
      transferBalance: transferResult.inputs.transferBalance,
      transferBalanceSelf: transferResult.inputs.transferBalanceSelf,
      hintTransfer: hintReceiver,
      hintLeftover: hintSender,
      proof: transferResult.proof,
      auditPart: auditPart,
      auditPartTransfer: auditPartTransfer
    )

    return TransferOperationWrapper(operation: operation, account: account, contractAddress: contractAddress)
  }

  /// Generate Rollover operation
  public func rollover() async throws -> RolloverOperationWrapper {
    let state = try await self.state()

    let prefixData = GeneralPrefixData(
      chainId: BigInt("534e5f5345504f4c4941", radix: 16)!,
      tongoAddress: BigInt(contractAddress.toHex().dropFirst(2), radix: 16)!
    )

    // Rollover doesn't need cipher balances - it's handled by contract
    let rolloverResult = try proveRollover(
      privateKey: privateKey,
      nonce: state.nonce,
      prefixData: prefixData
    )

    let newBalance = state.balance + state.pending
    let hint = try createAEBalanceHint(balance: newBalance, nonce: state.nonce + 1)

    let operation = RolloverOperation(
      to: rolloverResult.inputs.y,
      hint: hint,
      proof: rolloverResult.proof
    )

    return RolloverOperationWrapper(operation: operation, account: account, contractAddress: contractAddress)
  }

  /// Generate Withdraw operation
  /// Withdraws ERC20 tokens from confidential balance
  /// Reference: typescript-reference/tongo-sdk/src/account/account.ts:275-316
  public func withdraw(to: Felt, amount: BigInt) async throws -> WithdrawOperationWrapper {
    // Read raw state to get current cipher balance
    let rawState = try await self.rawState()

    let prefixData = GeneralPrefixData(
      chainId: BigInt("534e5f5345504f4c4941", radix: 16)!,
      tongoAddress: BigInt(contractAddress.toHex().dropFirst(2), radix: 16)!
    )

    // Convert Felt to BigInt for withdraw
    let toBigInt = BigInt(to.toHex().replacingOccurrences(of: "0x", with: ""), radix: 16) ?? BigInt(0)

    // Generate proof using actual stored cipher balance from contract
    // Reference: typescript-reference/tongo-sdk/src/account/account.ts:292-301
    // Contract currently expects 32-bit range proofs; using 32 for compatibility
    let bitSize = 32
    let withdrawResult = try proveWithdraw(
      privateKey: privateKey,
      initialBalance: rawState.decryptedBalance,
      amount: amount,
      to: toBigInt,
      initialCipherBalance: rawState.balance,  // Use actual stored cipher balance
      nonce: rawState.nonce,
      bitSize: bitSize,
      prefixData: prefixData
    )

    let newBalance = rawState.decryptedBalance - amount
    let hint = try createAEBalanceHint(balance: newBalance, nonce: rawState.nonce + 1)

    // Generate audit proof if auditor exists
    // Reference: typescript-reference/tongo-sdk/src/account/account.ts:304-305
    let auditPart: Audit? = try await {
      guard let auditorPubKey = try await auditorKey() else {
        return nil
      }

      let auditResult = try proveAudit(
        privateKey: privateKey,
        initialBalance: newBalance,
        initialCipherBalance: withdrawResult.newBalance,
        auditorPubKey: auditorPubKey
      )

      let auditHint = try createAEBalanceHintForAuditor(
        balance: newBalance,
        nonce: rawState.nonce + 1,
        auditorPubKey: auditorPubKey
      )

      return Audit(
        auditedBalance: auditResult.inputs.auditedBalance,
        hint: auditHint,
        proof: auditResult.proof
      )
    }()

    let operation = WithdrawOperation(
      from: withdrawResult.inputs.y,
      to: toBigInt,
      amount: amount,
      hint: hint,
      proof: withdrawResult.proof,
      auditPart: auditPart
    )

    return WithdrawOperationWrapper(operation: operation, account: account, contractAddress: contractAddress)
  }

  // MARK: - Helper Functions

  private func parsePoint(x: Felt, y: Felt) throws -> ProjectivePoint {
    let xBigInt = feltToBigInt(x)
    let yBigInt = feltToBigInt(y)
    return ProjectivePoint(x: xBigInt, y: yBigInt, z: 1)
  }

  private func feltToBigInt(_ felt: Felt) -> BigInt {
    return BigInt(felt.toHex().replacingOccurrences(of: "0x", with: ""), radix: 16) ?? BigInt(0)
  }

  /// Create an authenticated encrypted balance hint for the user
  /// Reference: typescript-reference/tongo-sdk/src/account/account.ts deriveSymmetricKeyForPubKey
  ///
  /// - Parameters:
  ///   - balance: The balance to encrypt
  ///   - nonce: The nonce for key derivation
  /// - Returns: AEBalance with encrypted balance
  /// - Throws: TongoError if encryption fails
  private func createAEBalanceHint(balance: BigInt, nonce: BigInt) throws -> AEBalance {
    // 1. Derive symmetric key using ECDH + HKDF
    //    For self-encryption, we use our own public key
    let affine = publicKey.toAffine()
    let pubKeyHex = "0x04" +
      String(affine.x, radix: 16).leftPadding(toLength: 64, withPad: "0") +
      String(affine.y, radix: 16).leftPadding(toLength: 64, withPad: "0")

    // ECDH: privateKey * publicKey
    let sharedSecret = try ECDiffieHellman(secret: privateKey, otherPublicKey: pubKeyHex)

    // Derive encryption key using HKDF
    let contractAddressHex = contractAddress.toHex()

    // Convert nonce to UInt64 (take low 64 bits)
    let nonceMask = BigInt(UInt64.max)
    let nonceU64 = UInt64(truncatingIfNeeded: (nonce & nonceMask))

    let derivedKey = try deriveSymmetricKey(
      secret: sharedSecret,
      nonce: nonceU64,
      contractAddress: contractAddressHex
    )

    // 2. Encrypt the balance using AEChaCha
    let cipher = try AEChaCha(key: Array(derivedKey))
    let aeBalanceBytes = try cipher.encryptBalance(balance)

    // 3. Convert to AEBalance (BigInt format for contract)
    return bytesToAEHint(aeBalanceBytes)
  }

  /// Create an authenticated encrypted balance hint for the auditor
  /// Similar to createAEBalanceHint but encrypts for the auditor's public key
  ///
  /// - Parameters:
  ///   - balance: The balance to encrypt
  ///   - nonce: The nonce for key derivation
  ///   - auditorPubKey: The auditor's public key
  /// - Returns: AEBalance with encrypted balance for auditor
  /// - Throws: TongoError if encryption fails
  private func createAEBalanceHintForAuditor(balance: BigInt, nonce: BigInt, auditorPubKey: ProjectivePoint) throws -> AEBalance {
    // 1. Derive symmetric key using ECDH + HKDF
    //    For auditor encryption, we use the auditor's public key
    let affine = auditorPubKey.toAffine()
    let pubKeyHex = "0x04" +
      String(affine.x, radix: 16).leftPadding(toLength: 64, withPad: "0") +
      String(affine.y, radix: 16).leftPadding(toLength: 64, withPad: "0")

    // ECDH: privateKey * auditorPublicKey
    let sharedSecret = try ECDiffieHellman(secret: privateKey, otherPublicKey: pubKeyHex)

    // Derive encryption key using HKDF
    let contractAddressHex = contractAddress.toHex()

    // Convert nonce to UInt64 (take low 64 bits)
    let nonceMask = BigInt(UInt64.max)
    let nonceU64 = UInt64(truncatingIfNeeded: (nonce & nonceMask))

    let derivedKey = try deriveSymmetricKey(
      secret: sharedSecret,
      nonce: nonceU64,
      contractAddress: contractAddressHex
    )

    // 2. Encrypt the balance using AEChaCha
    let cipher = try AEChaCha(key: Array(derivedKey))
    let aeBalanceBytes = try cipher.encryptBalance(balance)

    // 3. Convert to AEBalance (BigInt format for contract)
    return bytesToAEHint(aeBalanceBytes)
  }
}

// MARK: - Cairo Type Encoding Helpers

/// Convert BigInt to Cairo u256 format (low, high as u128)
private func bigIntToU256(_ value: BigInt) -> (low: Felt, high: Felt) {
  let mask128 = (BigInt(1) << 128) - 1
  let low = value & mask128
  let high = (value >> 128) & mask128
  return (Felt(low)!, Felt(high)!)
}

/// Convert BigInt to Cairo u512 format (limb0, limb1, limb2, limb3 as u128)
private func bigIntToU512(_ value: BigInt) -> (limb0: Felt, limb1: Felt, limb2: Felt, limb3: Felt) {
  let mask128 = (BigInt(1) << 128) - 1
  let limb0 = value & mask128
  let limb1 = (value >> 128) & mask128
  let limb2 = (value >> 256) & mask128
  let limb3 = (value >> 384) & mask128
  return (Felt(limb0)!, Felt(limb1)!, Felt(limb2)!, Felt(limb3)!)
}

// MARK: - Operation Wrappers

/// Wrapper for Fund operation that can generate calldata and approve
public struct FundOperationWrapper {
  public let operation: FundOperation
  public let account: StarknetAccount
  public let contractAddress: Felt
  public let rate: BigInt

  /// ERC20 token address (STRK on Sepolia)
  private let strkTokenAddress = Felt(fromHex: "0x04718f5a0fc34cc1af16a1cdee98ffb20c31f5cd61d6ab07201858f4287c938d")!

  /// Generate ERC20 approve call
  public func approveCall() -> StarknetCall {
    // Calculate actual ERC20 amount: amount * rate
    let erc20Amount = operation.amount * rate
    let erc20AmountU256 = bigIntToU256(erc20Amount)

    let approveCalldata: [Felt] = [
      contractAddress,  // spender
      erc20AmountU256.low,  // amount low (u256)
      erc20AmountU256.high  // amount high (u256)
    ]

    print("📦 Approve calldata (\(approveCalldata.count) felts):")
    for (i, felt) in approveCalldata.enumerated() {
      print("  [\(i)]: \(felt.toHex())")
    }

    return StarknetCall(
      contractAddress: strkTokenAddress,
      entrypoint: starknetSelector(from: "approve"),
      calldata: approveCalldata
    )
  }

  /// Generate Fund operation call
  public func fundCall() -> StarknetCall {
    var calldata: [Felt] = []

    // Encode Fund struct according to ABI
    // Fund {
    //   to: PubKey,         // 2 felts
    //   amount: felt252,    // 1 felt
    //   hint: AEBalance,    // 5 felts (u512 ciphertext + u256 nonce)
    //   proof: ProofOfFund, // 3 felts (Ax.x, Ax.y, sx)
    //   auditPart: Option   // 1 felt (0 for None)
    // }

    // to: PubKey
    let affine = operation.to.toAffine()
    calldata.append(Felt(affine.x)!)
    calldata.append(Felt(affine.y)!)

    // amount
    calldata.append(Felt(operation.amount)!)

    // hint: AEBalance - properly encoded according to ABI
    print("📝 Hint values before serialization:")
    print("   Ciphertext (hex): \(String(operation.hint.ciphertext, radix: 16))")
    print("   Ciphertext (decimal): \(operation.hint.ciphertext)")
    print("   Nonce (hex): \(String(operation.hint.nonce, radix: 16))")
    print("   Nonce (decimal): \(operation.hint.nonce)")

    // ciphertext: u512 (4 x u128 limbs)
    let ciphertext512 = bigIntToU512(operation.hint.ciphertext)
    calldata.append(ciphertext512.limb0)
    calldata.append(ciphertext512.limb1)
    calldata.append(ciphertext512.limb2)
    calldata.append(ciphertext512.limb3)
    // nonce: u256 (low, high as u128)
    let nonce256 = bigIntToU256(operation.hint.nonce)
    calldata.append(nonce256.low)
    calldata.append(nonce256.high)

    // proof: ProofOfFund
    let proofAx = operation.proof.Ax.toAffine()
    calldata.append(Felt(proofAx.x)!)
    calldata.append(Felt(proofAx.y)!)
    calldata.append(Felt(operation.proof.sx)!)

    // auditPart: Option<Audit>
    if let audit = operation.auditPart {
      // Option::Some (discriminant 0)
      calldata.append(Felt.zero)

      // Audit {
      //   auditedBalance: CipherBalance (4 felts)
      //   hint: AEBalance (6 felts)
      //   proof: ProofOfAudit (11 felts)
      // }

      // auditedBalance: CipherBalance
      let auditBalanceL = audit.auditedBalance.L.toAffine()
      let auditBalanceR = audit.auditedBalance.R.toAffine()
      calldata.append(Felt(auditBalanceL.x)!)
      calldata.append(Felt(auditBalanceL.y)!)
      calldata.append(Felt(auditBalanceR.x)!)
      calldata.append(Felt(auditBalanceR.y)!)

      // hint: AEBalance (u512 + u256)
      let auditHintCipher512 = bigIntToU512(audit.hint.ciphertext)
      calldata.append(auditHintCipher512.limb0)
      calldata.append(auditHintCipher512.limb1)
      calldata.append(auditHintCipher512.limb2)
      calldata.append(auditHintCipher512.limb3)
      let auditHintNonce256 = bigIntToU256(audit.hint.nonce)
      calldata.append(auditHintNonce256.low)
      calldata.append(auditHintNonce256.high)

      // proof: ProofOfAudit
      // IMPORTANT: Field order must match Cairo struct: Ax, AL0, AL1, AR1, sx, sb, sr
      let auditProofAx = audit.proof.Ax.toAffine()
      let auditProofAL0 = audit.proof.AL0.toAffine()
      let auditProofAL1 = audit.proof.AL1.toAffine()
      let auditProofAR1 = audit.proof.AR1.toAffine()
      calldata.append(Felt(auditProofAx.x)!)
      calldata.append(Felt(auditProofAx.y)!)
      calldata.append(Felt(auditProofAL0.x)!)
      calldata.append(Felt(auditProofAL0.y)!)
      calldata.append(Felt(auditProofAL1.x)!)
      calldata.append(Felt(auditProofAL1.y)!)
      calldata.append(Felt(auditProofAR1.x)!)
      calldata.append(Felt(auditProofAR1.y)!)
      calldata.append(Felt(audit.proof.sx)!)
      calldata.append(Felt(audit.proof.sb)!)  // Fixed: sb before sr
      calldata.append(Felt(audit.proof.sr)!)  // Fixed: sr after sb
    } else {
      // Option::None (discriminant 1)
      calldata.append(Felt(1))
    }

    // Debug: Print calldata
    print("📦 Fund calldata (\(calldata.count) felts):")
    for (i, felt) in calldata.enumerated() {
      print("  [\(i)]: \(felt.toHex())")
    }

    return StarknetCall(
      contractAddress: contractAddress,
      entrypoint: starknetSelector(from: "fund"),
      calldata: calldata
    )
  }

  /// Execute fund operation
  public func execute(provider: StarknetProviderProtocol) async throws -> Felt {
    let calls = [approveCall(), fundCall()]

    // Get nonce with .latest block ID (public Sepolia RPC doesn't support .preConfirmed)
    let nonce = try await provider.send(
      request: RequestBuilder.getNonce(of: account.address, at: .tag(.latest))
    )

    // Estimate fees with .latest block ID
    let signedTx = try account.signV3(
      calls: calls,
      params: StarknetInvokeParamsV3(nonce: nonce, resourceBounds: .zero),
      forFeeEstimation: true
    )
    let feeEstimate = try await provider.send(
      request: RequestBuilder.estimateFee(for: [signedTx], at: .tag(.latest), simulationFlags: [])
    )[0]

    // Execute with explicit params (prevents internal getNonce/estimateFee calls)
    let params = StarknetOptionalInvokeParamsV3(
      nonce: nonce,
      resourceBounds: feeEstimate.toResourceBounds()
    )
    let result = try await account.executeV3(calls: calls, params: params)
    let response: StarknetInvokeTransactionResponse = try await provider.send(request: result)
    return response.transactionHash
  }
}

/// Wrapper for Transfer operation
public struct TransferOperationWrapper {
  public let operation: TransferOperation
  public let account: StarknetAccount
  public let contractAddress: Felt

  public func toCall() -> StarknetCall {
    var calldata: [Felt] = []

    // from: PubKey (2 felts)
    let affineFrom = operation.from.toAffine()
    calldata.append(Felt(affineFrom.x)!)
    calldata.append(Felt(affineFrom.y)!)

    // to: PubKey (2 felts)
    let affineTo = operation.to.toAffine()
    calldata.append(Felt(affineTo.x)!)
    calldata.append(Felt(affineTo.y)!)

    // transferBalance: CipherBalance (4 felts)
    let tbL = operation.transferBalance.L.toAffine()
    let tbR = operation.transferBalance.R.toAffine()
    calldata.append(Felt(tbL.x)!)
    calldata.append(Felt(tbL.y)!)
    calldata.append(Felt(tbR.x)!)
    calldata.append(Felt(tbR.y)!)

    // transferBalanceSelf: CipherBalance (4 felts)
    let tbsL = operation.transferBalanceSelf.L.toAffine()
    let tbsR = operation.transferBalanceSelf.R.toAffine()
    calldata.append(Felt(tbsL.x)!)
    calldata.append(Felt(tbsL.y)!)
    calldata.append(Felt(tbsR.x)!)
    calldata.append(Felt(tbsR.y)!)

    // hintTransfer: AEBalance (6 felts)
    let hintTransferCipher512 = bigIntToU512(operation.hintTransfer.ciphertext)
    calldata.append(hintTransferCipher512.limb0)
    calldata.append(hintTransferCipher512.limb1)
    calldata.append(hintTransferCipher512.limb2)
    calldata.append(hintTransferCipher512.limb3)
    let hintTransferNonce256 = bigIntToU256(operation.hintTransfer.nonce)
    calldata.append(hintTransferNonce256.low)
    calldata.append(hintTransferNonce256.high)

    // hintLeftover: AEBalance (6 felts)
    let hintLeftoverCipher512 = bigIntToU512(operation.hintLeftover.ciphertext)
    calldata.append(hintLeftoverCipher512.limb0)
    calldata.append(hintLeftoverCipher512.limb1)
    calldata.append(hintLeftoverCipher512.limb2)
    calldata.append(hintLeftoverCipher512.limb3)
    let hintLeftoverNonce256 = bigIntToU256(operation.hintLeftover.nonce)
    calldata.append(hintLeftoverNonce256.low)
    calldata.append(hintLeftoverNonce256.high)

    // proof: ProofOfTransfer
    // Ax: StarkPoint (2 felts)
    let proofAx = operation.proof.Ax.toAffine()
    calldata.append(Felt(proofAx.x)!)
    calldata.append(Felt(proofAx.y)!)

    // Ar: StarkPoint (2 felts)
    let proofAr = operation.proof.Ar.toAffine()
    calldata.append(Felt(proofAr.x)!)
    calldata.append(Felt(proofAr.y)!)

    // Ar2: StarkPoint (2 felts)
    let proofAr2 = operation.proof.Ar2.toAffine()
    calldata.append(Felt(proofAr2.x)!)
    calldata.append(Felt(proofAr2.y)!)

    // Ab: StarkPoint (2 felts)
    let proofAb = operation.proof.Ab.toAffine()
    calldata.append(Felt(proofAb.x)!)
    calldata.append(Felt(proofAb.y)!)

    // Ab2: StarkPoint (2 felts)
    let proofAb2 = operation.proof.Ab2.toAffine()
    calldata.append(Felt(proofAb2.x)!)
    calldata.append(Felt(proofAb2.y)!)

    // Av: StarkPoint (2 felts)
    let proofAv = operation.proof.Av.toAffine()
    calldata.append(Felt(proofAv.x)!)
    calldata.append(Felt(proofAv.y)!)

    // Av2: StarkPoint (2 felts)
    let proofAv2 = operation.proof.Av2.toAffine()
    calldata.append(Felt(proofAv2.x)!)
    calldata.append(Felt(proofAv2.y)!)

    // Abar: StarkPoint (2 felts)
    let proofAbar = operation.proof.Abar.toAffine()
    calldata.append(Felt(proofAbar.x)!)
    calldata.append(Felt(proofAbar.y)!)

    // sx, sr, sb, sb2, sr2: felt252 (5 felts)
    calldata.append(Felt(operation.proof.sx)!)
    calldata.append(Felt(operation.proof.sr)!)
    calldata.append(Felt(operation.proof.sb)!)
    calldata.append(Felt(operation.proof.sb2)!)
    calldata.append(Felt(operation.proof.sr2)!)

    // Raux: StarkPoint (2 felts)
    let proofRaux = operation.proof.Raux.toAffine()
    calldata.append(Felt(proofRaux.x)!)
    calldata.append(Felt(proofRaux.y)!)

    // range: Range
    // commitments: Span<StarkPoint>
    calldata.append(Felt(clamping: operation.proof.range.commitments.count))
    for commitment in operation.proof.range.commitments {
      let affineCommit = commitment.toAffine()
      calldata.append(Felt(affineCommit.x)!)
      calldata.append(Felt(affineCommit.y)!)
    }

    // proofs: Span<bitProof>
    calldata.append(Felt(clamping: operation.proof.range.proofs.count))
    for bitProof in operation.proof.range.proofs {
      let affineA0 = bitProof.A0.toAffine()
      calldata.append(Felt(affineA0.x)!)
      calldata.append(Felt(affineA0.y)!)

      let affineA1 = bitProof.A1.toAffine()
      calldata.append(Felt(affineA1.x)!)
      calldata.append(Felt(affineA1.y)!)

      calldata.append(Felt(bitProof.c0)!)
      calldata.append(Felt(bitProof.s0)!)
      calldata.append(Felt(bitProof.s1)!)
    }

    // Raux2: StarkPoint (2 felts)
    let proofRaux2 = operation.proof.Raux2.toAffine()
    calldata.append(Felt(proofRaux2.x)!)
    calldata.append(Felt(proofRaux2.y)!)

    // range2: Range
    // commitments: Span<StarkPoint>
    calldata.append(Felt(clamping: operation.proof.range2.commitments.count))
    for commitment in operation.proof.range2.commitments {
      let affineCommit = commitment.toAffine()
      calldata.append(Felt(affineCommit.x)!)
      calldata.append(Felt(affineCommit.y)!)
    }

    // proofs: Span<bitProof>
    calldata.append(Felt(clamping: operation.proof.range2.proofs.count))
    for bitProof in operation.proof.range2.proofs {
      let affineA0 = bitProof.A0.toAffine()
      calldata.append(Felt(affineA0.x)!)
      calldata.append(Felt(affineA0.y)!)

      let affineA1 = bitProof.A1.toAffine()
      calldata.append(Felt(affineA1.x)!)
      calldata.append(Felt(affineA1.y)!)

      calldata.append(Felt(bitProof.c0)!)
      calldata.append(Felt(bitProof.s0)!)
      calldata.append(Felt(bitProof.s1)!)
    }

    // auditPart: Option<Audit>
    if let audit = operation.auditPart {
      calldata.append(Felt.zero)  // Some discriminant

      // auditedBalance: CipherBalance (4 felts)
      let auditBalanceL = audit.auditedBalance.L.toAffine()
      let auditBalanceR = audit.auditedBalance.R.toAffine()
      calldata.append(Felt(auditBalanceL.x)!)
      calldata.append(Felt(auditBalanceL.y)!)
      calldata.append(Felt(auditBalanceR.x)!)
      calldata.append(Felt(auditBalanceR.y)!)

      // hint: AEBalance (6 felts)
      let auditHintCipher512 = bigIntToU512(audit.hint.ciphertext)
      calldata.append(auditHintCipher512.limb0)
      calldata.append(auditHintCipher512.limb1)
      calldata.append(auditHintCipher512.limb2)
      calldata.append(auditHintCipher512.limb3)
      let auditHintNonce256 = bigIntToU256(audit.hint.nonce)
      calldata.append(auditHintNonce256.low)
      calldata.append(auditHintNonce256.high)

      // proof: ProofOfAudit (11 felts)
      let auditProofAx = audit.proof.Ax.toAffine()
      let auditProofAL0 = audit.proof.AL0.toAffine()
      let auditProofAL1 = audit.proof.AL1.toAffine()
      let auditProofAR1 = audit.proof.AR1.toAffine()
      calldata.append(Felt(auditProofAx.x)!)
      calldata.append(Felt(auditProofAx.y)!)
      calldata.append(Felt(auditProofAL0.x)!)
      calldata.append(Felt(auditProofAL0.y)!)
      calldata.append(Felt(auditProofAL1.x)!)
      calldata.append(Felt(auditProofAL1.y)!)
      calldata.append(Felt(auditProofAR1.x)!)
      calldata.append(Felt(auditProofAR1.y)!)
      calldata.append(Felt(audit.proof.sx)!)
      calldata.append(Felt(audit.proof.sb)!)  // Fixed: sb before sr
      calldata.append(Felt(audit.proof.sr)!)  // Fixed: sr after sb
    } else {
      calldata.append(Felt(1))  // None discriminant
    }

    // auditPartTransfer: Option<Audit>
    if let audit = operation.auditPartTransfer {
      calldata.append(Felt.zero)  // Some discriminant

      // auditedBalance: CipherBalance (4 felts)
      let auditBalanceL = audit.auditedBalance.L.toAffine()
      let auditBalanceR = audit.auditedBalance.R.toAffine()
      calldata.append(Felt(auditBalanceL.x)!)
      calldata.append(Felt(auditBalanceL.y)!)
      calldata.append(Felt(auditBalanceR.x)!)
      calldata.append(Felt(auditBalanceR.y)!)

      // hint: AEBalance (6 felts)
      let auditHintCipher512 = bigIntToU512(audit.hint.ciphertext)
      calldata.append(auditHintCipher512.limb0)
      calldata.append(auditHintCipher512.limb1)
      calldata.append(auditHintCipher512.limb2)
      calldata.append(auditHintCipher512.limb3)
      let auditHintNonce256 = bigIntToU256(audit.hint.nonce)
      calldata.append(auditHintNonce256.low)
      calldata.append(auditHintNonce256.high)

      // proof: ProofOfAudit (11 felts)
      let auditProofAx = audit.proof.Ax.toAffine()
      let auditProofAL0 = audit.proof.AL0.toAffine()
      let auditProofAL1 = audit.proof.AL1.toAffine()
      let auditProofAR1 = audit.proof.AR1.toAffine()
      calldata.append(Felt(auditProofAx.x)!)
      calldata.append(Felt(auditProofAx.y)!)
      calldata.append(Felt(auditProofAL0.x)!)
      calldata.append(Felt(auditProofAL0.y)!)
      calldata.append(Felt(auditProofAL1.x)!)
      calldata.append(Felt(auditProofAL1.y)!)
      calldata.append(Felt(auditProofAR1.x)!)
      calldata.append(Felt(auditProofAR1.y)!)
      calldata.append(Felt(audit.proof.sx)!)
      calldata.append(Felt(audit.proof.sb)!)  // Fixed: sb before sr
      calldata.append(Felt(audit.proof.sr)!)  // Fixed: sr after sb
    } else {
      calldata.append(Felt(1))  // None discriminant
    }

    return StarknetCall(
      contractAddress: contractAddress,
      entrypoint: starknetSelector(from: "transfer"),
      calldata: calldata
    )
  }

  public func execute(provider: StarknetProviderProtocol) async throws -> Felt {
    let call = toCall()

    // Get nonce with .latest block ID (public Sepolia RPC doesn't support .preConfirmed)
    let nonce = try await provider.send(
      request: RequestBuilder.getNonce(of: account.address, at: .tag(.latest))
    )

    // Estimate fees with .latest block ID
    let signedTx = try account.signV3(
      calls: [call],
      params: StarknetInvokeParamsV3(nonce: nonce, resourceBounds: .zero),
      forFeeEstimation: true
    )
    let feeEstimate = try await provider.send(
      request: RequestBuilder.estimateFee(for: [signedTx], at: .tag(.latest), simulationFlags: [])
    )[0]

    // Execute with explicit params (prevents internal getNonce/estimateFee calls)
    let params = StarknetOptionalInvokeParamsV3(
      nonce: nonce,
      resourceBounds: feeEstimate.toResourceBounds()
    )
    let result = try await account.executeV3(calls: [call], params: params)
    let response: StarknetInvokeTransactionResponse = try await provider.send(request: result)
    return response.transactionHash
  }
}

/// Wrapper for Rollover operation
public struct RolloverOperationWrapper {
  public let operation: RolloverOperation
  public let account: StarknetAccount
  public let contractAddress: Felt

  public func toCall() -> StarknetCall {
    var calldata: [Felt] = []

    // to: PubKey
    let affine = operation.to.toAffine()
    calldata.append(Felt(affine.x)!)
    calldata.append(Felt(affine.y)!)

    // hint: AEBalance (6 felts: u512 ciphertext + u256 nonce)
    let hintCipher512 = bigIntToU512(operation.hint.ciphertext)
    calldata.append(hintCipher512.limb0)
    calldata.append(hintCipher512.limb1)
    calldata.append(hintCipher512.limb2)
    calldata.append(hintCipher512.limb3)
    let hintNonce256 = bigIntToU256(operation.hint.nonce)
    calldata.append(hintNonce256.low)
    calldata.append(hintNonce256.high)

    // proof: ProofOfRollOver
    let proofAx = operation.proof.Ax.toAffine()
    calldata.append(Felt(proofAx.x)!)
    calldata.append(Felt(proofAx.y)!)
    calldata.append(Felt(operation.proof.sx)!)

    return StarknetCall(
      contractAddress: contractAddress,
      entrypoint: starknetSelector(from: "rollover"),
      calldata: calldata
    )
  }

  public func execute(provider: StarknetProviderProtocol) async throws -> Felt {
    let call = toCall()

    // Get nonce with .latest block ID (public Sepolia RPC doesn't support .preConfirmed)
    let nonce = try await provider.send(
      request: RequestBuilder.getNonce(of: account.address, at: .tag(.latest))
    )

    // Estimate fees with .latest block ID
    let signedTx = try account.signV3(
      calls: [call],
      params: StarknetInvokeParamsV3(nonce: nonce, resourceBounds: .zero),
      forFeeEstimation: true
    )
    let feeEstimate = try await provider.send(
      request: RequestBuilder.estimateFee(for: [signedTx], at: .tag(.latest), simulationFlags: [])
    )[0]

    // Execute with explicit params (prevents internal getNonce/estimateFee calls)
    let params = StarknetOptionalInvokeParamsV3(
      nonce: nonce,
      resourceBounds: feeEstimate.toResourceBounds()
    )
    let result = try await account.executeV3(calls: [call], params: params)
    let response: StarknetInvokeTransactionResponse = try await provider.send(request: result)
    return response.transactionHash
  }
}

/// Wrapper for Withdraw operation
public struct WithdrawOperationWrapper {
  public let operation: WithdrawOperation
  public let account: StarknetAccount
  public let contractAddress: Felt

  public func toCall() -> StarknetCall {
    var calldata: [Felt] = []

    // from: PubKey (2 felts)
    let affineFrom = operation.from.toAffine()
    calldata.append(Felt(affineFrom.x)!)
    calldata.append(Felt(affineFrom.y)!)

    // to: ContractAddress (1 felt)
    calldata.append(Felt(operation.to)!)

    // amount: felt252 (1 felt)
    calldata.append(Felt(operation.amount)!)

    // hint: AEBalance (6 felts: u512 ciphertext + u256 nonce)
    let hintCipher512 = bigIntToU512(operation.hint.ciphertext)
    calldata.append(hintCipher512.limb0)
    calldata.append(hintCipher512.limb1)
    calldata.append(hintCipher512.limb2)
    calldata.append(hintCipher512.limb3)
    let hintNonce256 = bigIntToU256(operation.hint.nonce)
    calldata.append(hintNonce256.low)
    calldata.append(hintNonce256.high)

    // proof: ProofOfWithdraw
    // Ax: StarkPoint (2 felts)
    let proofAx = operation.proof.Ax.toAffine()
    calldata.append(Felt(proofAx.x)!)
    calldata.append(Felt(proofAx.y)!)

    // Ar: StarkPoint (2 felts)
    let proofAr = operation.proof.Ar.toAffine()
    calldata.append(Felt(proofAr.x)!)
    calldata.append(Felt(proofAr.y)!)

    // A: StarkPoint (2 felts)
    let proofA = operation.proof.A.toAffine()
    calldata.append(Felt(proofA.x)!)
    calldata.append(Felt(proofA.y)!)

    // Av: StarkPoint (2 felts)
    let proofAv = operation.proof.Av.toAffine()
    calldata.append(Felt(proofAv.x)!)
    calldata.append(Felt(proofAv.y)!)

    // sx, sb, sr: felt252 (3 felts)
    calldata.append(Felt(operation.proof.sx)!)
    calldata.append(Felt(operation.proof.sb)!)
    calldata.append(Felt(operation.proof.sr)!)

    // Raux: StarkPoint (2 felts)
    let proofRaux = operation.proof.Raux.toAffine()
    calldata.append(Felt(proofRaux.x)!)
    calldata.append(Felt(proofRaux.y)!)

    // range: Range
    // commitments: Span<StarkPoint>
    calldata.append(Felt(clamping: operation.proof.range.commitments.count))
    for commitment in operation.proof.range.commitments {
      let affineCommit = commitment.toAffine()
      calldata.append(Felt(affineCommit.x)!)
      calldata.append(Felt(affineCommit.y)!)
    }

    // proofs: Span<bitProof>
    calldata.append(Felt(clamping: operation.proof.range.proofs.count))
    for bitProof in operation.proof.range.proofs {
      // A0: StarkPoint (2 felts)
      let affineA0 = bitProof.A0.toAffine()
      calldata.append(Felt(affineA0.x)!)
      calldata.append(Felt(affineA0.y)!)

      // A1: StarkPoint (2 felts)
      let affineA1 = bitProof.A1.toAffine()
      calldata.append(Felt(affineA1.x)!)
      calldata.append(Felt(affineA1.y)!)

      // c0, s0, s1: felt252 (3 felts)
      calldata.append(Felt(bitProof.c0)!)
      calldata.append(Felt(bitProof.s0)!)
      calldata.append(Felt(bitProof.s1)!)
    }

    // auditPart: Option<Audit>
    if let audit = operation.auditPart {
      calldata.append(Felt.zero)  // Some discriminant

      // auditedBalance: CipherBalance (4 felts)
      let auditBalanceL = audit.auditedBalance.L.toAffine()
      let auditBalanceR = audit.auditedBalance.R.toAffine()
      calldata.append(Felt(auditBalanceL.x)!)
      calldata.append(Felt(auditBalanceL.y)!)
      calldata.append(Felt(auditBalanceR.x)!)
      calldata.append(Felt(auditBalanceR.y)!)

      // hint: AEBalance (6 felts)
      let auditHintCipher512 = bigIntToU512(audit.hint.ciphertext)
      calldata.append(auditHintCipher512.limb0)
      calldata.append(auditHintCipher512.limb1)
      calldata.append(auditHintCipher512.limb2)
      calldata.append(auditHintCipher512.limb3)
      let auditHintNonce256 = bigIntToU256(audit.hint.nonce)
      calldata.append(auditHintNonce256.low)
      calldata.append(auditHintNonce256.high)

      // proof: ProofOfAudit (11 felts)
      let auditProofAx = audit.proof.Ax.toAffine()
      let auditProofAL0 = audit.proof.AL0.toAffine()
      let auditProofAL1 = audit.proof.AL1.toAffine()
      let auditProofAR1 = audit.proof.AR1.toAffine()
      calldata.append(Felt(auditProofAx.x)!)
      calldata.append(Felt(auditProofAx.y)!)
      calldata.append(Felt(auditProofAL0.x)!)
      calldata.append(Felt(auditProofAL0.y)!)
      calldata.append(Felt(auditProofAL1.x)!)
      calldata.append(Felt(auditProofAL1.y)!)
      calldata.append(Felt(auditProofAR1.x)!)
      calldata.append(Felt(auditProofAR1.y)!)
      calldata.append(Felt(audit.proof.sx)!)
      calldata.append(Felt(audit.proof.sb)!)  // Fixed: sb before sr
      calldata.append(Felt(audit.proof.sr)!)  // Fixed: sr after sb
    } else {
      calldata.append(Felt(1))  // None discriminant
    }

    return StarknetCall(
      contractAddress: contractAddress,
      entrypoint: starknetSelector(from: "withdraw"),
      calldata: calldata
    )
  }

  public func execute(provider: StarknetProviderProtocol) async throws -> Felt {
    let call = toCall()

    // Get nonce with .latest block ID (public Sepolia RPC doesn't support .preConfirmed)
    let nonce = try await provider.send(
      request: RequestBuilder.getNonce(of: account.address, at: .tag(.latest))
    )

    // Estimate fees with .latest block ID
    let signedTx = try account.signV3(
      calls: [call],
      params: StarknetInvokeParamsV3(nonce: nonce, resourceBounds: .zero),
      forFeeEstimation: true
    )
    let feeEstimate = try await provider.send(
      request: RequestBuilder.estimateFee(for: [signedTx], at: .tag(.latest), simulationFlags: [])
    )[0]

    // Execute with explicit params (prevents internal getNonce/estimateFee calls)
    let params = StarknetOptionalInvokeParamsV3(
      nonce: nonce,
      resourceBounds: feeEstimate.toResourceBounds()
    )
    let result = try await account.executeV3(calls: [call], params: params)
    let response: StarknetInvokeTransactionResponse = try await provider.send(request: result)
    return response.transactionHash
  }
}
