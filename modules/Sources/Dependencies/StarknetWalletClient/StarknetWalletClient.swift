import Foundation
import ComposableArchitecture
@preconcurrency import Starknet
@preconcurrency import GhostWalletSDK
import BigInt

public enum StarknetWalletClientError: Error, Equatable {
    case invalidHex(String)
    case invalidMnemonic
    case notImplemented
    case alreadyDeployed
    case invalidBalanceResponse
}

public struct StarknetAccountData: Equatable, Sendable {
    public let privateKeyHex: String
    public let publicKeyHex: String
    public let addressHex: String
    public let classHashHex: String
    public let saltHex: String
    public let constructorCalldata: [String]
    
    public init(
        privateKeyHex: String,
        publicKeyHex: String,
        addressHex: String,
        classHashHex: String,
        saltHex: String,
        constructorCalldata: [String]
    ) {
        self.privateKeyHex = privateKeyHex
        self.publicKeyHex = publicKeyHex
        self.addressHex = addressHex
        self.classHashHex = classHashHex
        self.saltHex = saltHex
        self.constructorCalldata = constructorCalldata
    }
}

extension DependencyValues {
    public var starknetWalletClient: StarknetWalletClient {
        get { self[StarknetWalletClient.self] }
        set { self[StarknetWalletClient.self] = newValue }
    }
}

@DependencyClient
public struct StarknetWalletClient: Sendable {
    /// Derive Starknet keys and contract address from a mnemonic.
    public var deriveAccount: @Sendable (
        _ mnemonic: String,
        _ passphrase: String,
        _ derivationPath: String,
        _ classHashHex: String,
        _ saltHex: String?
    ) throws -> StarknetAccountData
    
    /// Fetch STRK balance for an account on a given network.
    /// Fetch balances (STRK and ETH) as hex uint256 strings (0x…).
    public var balance: @Sendable (_ account: StarknetAccountData, _ network: StarknetNetwork) async throws -> (strk: String, eth: String)
    
    /// Transfer STRK and return the transaction hash.
    public var transfer: @Sendable (
        _ account: StarknetAccountData,
        _ toAddressHex: String,
        _ amountHex: String,
        _ network: StarknetNetwork
    ) async throws -> Felt
    
    /// Deploy the account contract (if not yet deployed).
    public var deployAccount: @Sendable (
        _ account: StarknetAccountData,
        _ network: StarknetNetwork
    ) async throws -> Felt
    
    /// Handy network presets.
    public var mainnet: StarknetNetwork = .mainnet
    public var sepolia: StarknetNetwork = .sepolia
}

extension StarknetWalletClient {
    private static let defaultDerivationPath = "m/44'/9004'/0'/0/0"
    
    private static func derive(
        mnemonic: String,
        passphrase: String,
        derivationPath: String,
        classHashHex: String,
        saltHex: String?
    ) throws -> StarknetAccountData {
        let path = derivationPath.isEmpty ? defaultDerivationPath : derivationPath
        let privKeyHex = try StarknetHD.starkPrivateKeyHex(
            mnemonic: mnemonic,
            passphrase: passphrase,
            path: path
        )
        let signer = try StarknetHD.signer(
            mnemonic: mnemonic,
            passphrase: passphrase,
            path: path
        )
        
        guard let classHash = Felt(fromHex: classHashHex) else {
            throw StarknetWalletClientError.invalidHex(classHashHex)
        }
        let saltFelt = saltHex.flatMap { Felt(fromHex: $0) } ?? .zero
        let derived = AccountDerivation.deriveAccountAddress(
            from: signer,
            config: .init(classHash: classHash, salt: saltFelt)
        )
        
        return StarknetAccountData(
            privateKeyHex: privKeyHex,
            publicKeyHex: padHex64(signer.publicKey.toHex()),
            addressHex: padHex64(derived.address.toHex()),
            classHashHex: padHex64(derived.classHash.toHex()),
            saltHex: padHex64(saltFelt.toHex()),
            constructorCalldata: derived.constructorCalldata.map { padHex64($0.toHex()) }
        )
    }
    
    /// Ensure hex strings are normalized to `0x` + 64 chars with leading zeros.
    private static func padHex64(_ hex: String) -> String {
        let trimmed = hex.lowercased().replacingOccurrences(of: "0x", with: "")
        let padded = String(repeating: "0", count: max(0, 64 - trimmed.count)) + trimmed
        return "0x" + padded
    }
    
    public static let liveImplementation = StarknetWalletClient(
        deriveAccount: { mnemonic, passphrase, derivationPath, classHashHex, saltHex in
            try derive(
                mnemonic: mnemonic,
                passphrase: passphrase,
                derivationPath: derivationPath,
                classHashHex: classHashHex,
                saltHex: saltHex
            )
        },
        balance: { account, network in
            // Use custom RPC for Sepolia as requested; fall back to provided network otherwise.
            let rpcURL: URL = network.name.lowercased().contains("sepolia")
                ? URL(string: "https://starknet-sepolia.g.alchemy.com/starknet/version/rpc/v0_9/B-Gw-B-hV805x00WY6hXRJc3OMqU-zxQ")!
                : network.rpcURL
            
            let provider = StarknetProvider(url: rpcURL)
            guard let feltAddress = Felt(fromHex: account.addressHex) else {
                throw StarknetWalletClientError.invalidHex(account.addressHex)
            }
            
            func fetchTokenBalance(_ tokenHex: String) async throws -> BigUInt? {
                guard let tokenFelt = Felt(fromHex: tokenHex) else { return nil }
                let call = StarknetCall(
                    contractAddress: tokenFelt,
                    entrypoint: starknetSelector(from: "balanceOf"),
                    calldata: [feltAddress]
                )
                let result = try await provider.send(
                    request: RequestBuilder.callContract(call, at: .tag(.latest))
                )
                guard result.count >= 2 else { return nil }
                let low = result[0].value
                let high = result[1].value
                return high << 128 | low
            }
            
            // Try STRK and ETH tokens (Sepolia/testnet)
            let strkToken = "0x04718f5a0fc34cc1af16a1cdee98ffb20c31f5cd61d6ab07201858f4287c938d"
            let ethToken = "0x049d36570d4e46f48e99674bd3fcc84644ddd6b96f7c741b1562b82f9e004dc7"
            
            let strk = try await fetchTokenBalance(strkToken) ?? .zero
            let eth = try await fetchTokenBalance(ethToken) ?? .zero
            
            print("Starknet balance fetch:")
            print("  address: \(account.addressHex)")
            print("  strk: \(strk)")
            print("  eth: \(eth)")
            print("  rpc: \(rpcURL)")
            
            return (
                strk: "0x" + String(strk, radix: 16),
                eth: "0x" + String(eth, radix: 16)
            )
        },
        transfer: { account, toAddressHex, amountHex, network in
            let rpcURL: URL = network.name.lowercased().contains("sepolia")
                ? URL(string: "https://starknet-sepolia.g.alchemy.com/starknet/version/rpc/v0_9/B-Gw-B-hV805x00WY6hXRJc3OMqU-zxQ")!
                : network.rpcURL

            guard
                let addressFelt = Felt(fromHex: account.addressHex),
                let pkFelt = Felt(fromHex: account.privateKeyHex),
                let toFelt = Felt(fromHex: toAddressHex)
            else {
                throw StarknetWalletClientError.invalidHex("transfer inputs")
            }

            let provider = StarknetProvider(url: rpcURL)
            let signer = StarkCurveSigner(privateKey: pkFelt)!
            let acc = StarknetAccount(
                address: addressFelt,
                signer: signer,
                provider: provider,
                chainId: network.chainId,
                cairoVersion: .one
            )

            // Amount as uint256 (low, high)
            let cleaned = amountHex.replacingOccurrences(of: "0x", with: "")
            guard let amountBig = BigUInt(cleaned, radix: 16) else {
                throw StarknetWalletClientError.invalidHex(amountHex)
            }
            let divisor = BigUInt(1) << 128
            let (high, low) = amountBig.quotientAndRemainder(dividingBy: divisor)
            guard
                let lowFelt = Felt(fromHex: "0x" + String(low, radix: 16)),
                let highFelt = Felt(fromHex: "0x" + String(high, radix: 16))
            else {
                throw StarknetWalletClientError.invalidHex("amount split")
            }

            let strkToken = Felt(fromHex: "0x04718f5a0fc34cc1af16a1cdee98ffb20c31f5cd61d6ab07201858f4287c938d")!
            let call = StarknetCall(
                contractAddress: strkToken,
                entrypoint: starknetSelector(from: "transfer"),
                calldata: [toFelt, lowFelt, highFelt]
            )

            let request = try await acc.executeV3(calls: [call], params: StarknetOptionalInvokeParamsV3())
            let response: StarknetInvokeTransactionResponse = try await provider.send(request: request)
            return response.transactionHash
        },
        deployAccount: { account, network in
            let rpcURL: URL = network.name.lowercased().contains("sepolia")
                ? URL(string: "https://starknet-sepolia.g.alchemy.com/starknet/version/rpc/v0_9/B-Gw-B-hV805x00WY6hXRJc3OMqU-zxQ")!
                : network.rpcURL

            let provider = StarknetProvider(url: rpcURL)
            guard
                let addressFelt = Felt(fromHex: account.addressHex),
                let classHashFelt = Felt(fromHex: account.classHashHex),
                let pkFelt = Felt(fromHex: account.privateKeyHex)
            else {
                throw StarknetWalletClientError.invalidHex("deploy inputs")
            }
            let signer = StarkCurveSigner(privateKey: pkFelt)!
            let acc = StarknetAccount(
                address: addressFelt,
                signer: signer,
                provider: provider,
                chainId: network.chainId,
                cairoVersion: .one
            )

            // Build deploy tx using constructor calldata and salt
            let calldataFelts = account.constructorCalldata.compactMap { Felt(fromHex: $0) }
            let salt = Felt(fromHex: account.saltHex) ?? .zero

            // Estimate fee: sign deploy tx for estimation, then call estimateFee
            let feeParams = StarknetDeployAccountParamsV3(
                nonce: .zero,
                resourceBounds: .zero
            )
            let estimationTx = try acc.signDeployAccountV3(
                classHash: classHashFelt,
                calldata: calldataFelts,
                salt: salt,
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
                throw StarknetWalletClientError.notImplemented
            }
            let resourceBounds = feeEstimate.toResourceBounds()

            // Sign deploy tx
            let signed = try acc.signDeployAccountV3(
                classHash: classHashFelt,
                calldata: calldataFelts,
                salt: salt,
                resourceBounds: resourceBounds
            )

            // Submit deploy (addDeployAccountTransaction expects StarknetDeployAccountTransactionV3)
            let response: StarknetDeployAccountResponse = try await provider.send(
                request: RequestBuilder.addDeployAccountTransaction(signed)
            )
            return response.transactionHash
        },
        mainnet: .mainnet,
        sepolia: .sepolia
    )
    
    public static let testImplementation = StarknetWalletClient(
        deriveAccount: { mnemonic, passphrase, derivationPath, classHashHex, saltHex in
            try derive(
                mnemonic: mnemonic,
                passphrase: passphrase,
                derivationPath: derivationPath,
                classHashHex: classHashHex,
                saltHex: saltHex
            )
        },
        balance: { _, _ in (strk: "0x0", eth: "0x0") },
        transfer: { _, _, _, _ in .zero },
        deployAccount: { _, _ in .zero },
        mainnet: .mainnet,
        sepolia: .sepolia
    )
}

extension StarknetWalletClient: DependencyKey {
    public static let liveValue: StarknetWalletClient = liveImplementation
    public static let previewValue: StarknetWalletClient = testImplementation
}

extension StarknetWalletClient: TestDependencyKey {
    public static let testValue: StarknetWalletClient = testImplementation
}
