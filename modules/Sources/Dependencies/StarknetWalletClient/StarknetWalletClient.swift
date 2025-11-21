import Foundation
import ComposableArchitecture
@preconcurrency import Starknet
import GhostWalletSDK

public enum StarknetWalletClientError: Error, Equatable {
    case invalidHex(String)
    case invalidMnemonic
}

public struct StarknetAccountData: Equatable, Sendable {
    public let privateKeyHex: String
    public let publicKeyHex: String
    public let addressHex: String
    public let classHashHex: String
    public let constructorCalldata: [String]
    
    public init(
        privateKeyHex: String,
        publicKeyHex: String,
        addressHex: String,
        classHashHex: String,
        constructorCalldata: [String]
    ) {
        self.privateKeyHex = privateKeyHex
        self.publicKeyHex = publicKeyHex
        self.addressHex = addressHex
        self.classHashHex = classHashHex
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
    public var balance: @Sendable (_ account: StarknetAccountData, _ network: StarknetNetwork) async throws -> Felt
    
    /// Transfer STRK and return the transaction hash.
    public var transfer: @Sendable (
        _ account: StarknetAccountData,
        _ toAddressHex: String,
        _ amountHex: String,
        _ network: StarknetNetwork
    ) async throws -> Felt
    
    /// Handy network presets.
    public var mainnet: StarknetNetwork
    public var sepolia: StarknetNetwork
    
    public init(
        deriveAccount: @escaping @Sendable (
            _ mnemonic: String,
            _ passphrase: String,
            _ derivationPath: String,
            _ classHashHex: String,
            _ saltHex: String?
        ) throws -> StarknetAccountData,
        balance: @escaping @Sendable (_ account: StarknetAccountData, _ network: StarknetNetwork) async throws -> Felt,
        transfer: @escaping @Sendable (
            _ account: StarknetAccountData,
            _ toAddressHex: String,
            _ amountHex: String,
            _ network: StarknetNetwork
        ) async throws -> Felt,
        mainnet: StarknetNetwork,
        sepolia: StarknetNetwork
    ) {
        self.deriveAccount = deriveAccount
        self.balance = balance
        self.transfer = transfer
        self.mainnet = mainnet
        self.sepolia = sepolia
    }
}

extension StarknetWalletClient {
    private static let defaultDerivationPath = "m/44'/9004'/0'/0/0"
    
    public static let liveValue = StarknetWalletClient(
        deriveAccount: { mnemonic, passphrase, derivationPath, classHashHex, saltHex in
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
                publicKeyHex: signer.publicKey.toHex(),
                addressHex: derived.address.toHex(),
                classHashHex: derived.classHash.toHex(),
                constructorCalldata: derived.constructorCalldata.map { $0.toHex() }
            )
        },
        balance: { account, network in
            let wallet = try StarknetWallet(
                privateKeyHex: account.privateKeyHex,
                accountAddressHex: account.addressHex,
                network: network
            )
            guard let feltAddress = Felt(fromHex: account.addressHex) else {
                throw StarknetWalletClientError.invalidHex(account.addressHex)
            }
            let starkAddress = StarkAddress(felt: feltAddress)
            return try await wallet.strkBalance(user: starkAddress)
        },
        transfer: { account, toAddressHex, amountHex, network in
            let wallet = try StarknetWallet(
                privateKeyHex: account.privateKeyHex,
                accountAddressHex: account.addressHex,
                network: network
            )
            guard let toFelt = Felt(fromHex: toAddressHex) else {
                throw StarknetWalletClientError.invalidHex(toAddressHex)
            }
            guard let amount = Felt(fromHex: amountHex) else {
                throw StarknetWalletClientError.invalidHex(amountHex)
            }
            let starkAddress = StarkAddress(felt: toFelt)
            return try await wallet.transferSTRK(to: starkAddress, amount: amount)
        },
        mainnet: .mainnet,
        sepolia: .sepolia
    )
    
    public static let testValue = StarknetWalletClient(
        deriveAccount: { _, _, _, _, _ in
            StarknetAccountData(
                privateKeyHex: "0x00",
                publicKeyHex: "0x00",
                addressHex: "0x00",
                classHashHex: "0x00",
                constructorCalldata: []
            )
        },
        balance: { _, _ in .zero },
        transfer: { _, _, _, _ in .zero },
        mainnet: .mainnet,
        sepolia: .sepolia
    )
}
