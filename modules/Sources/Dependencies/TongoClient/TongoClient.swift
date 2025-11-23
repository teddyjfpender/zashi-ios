import Foundation
import ComposableArchitecture
@preconcurrency import Starknet
@preconcurrency import GhostWalletSDK // brings TongoAccount, StarknetHD, AccountDerivation, etc.
@preconcurrency import Tongo
import BigInt

public enum TongoClientError: Error, Equatable {
    case invalidHex(String)
    case derivationFailed
    case noAccount
    case opFailed(String)
}

public struct TongoAccountState: Equatable, Sendable {
    public let addressHex: String
    public let publicKeyHex: String
    public let balance: BigInt
    public let pending: BigInt
    public let nonce: BigInt
    public let index: Int
}

public struct TongoDiscoveryResult: Equatable, Sendable {
    public let active: TongoAccountState?
    public let nextReceive: (index: Int, addressHex: String, publicKeyHex: String)?
    public let discovered: [TongoAccountState]
}

extension TongoDiscoveryResult {
    public static func == (lhs: TongoDiscoveryResult, rhs: TongoDiscoveryResult) -> Bool {
        lhs.active == rhs.active &&
        lhs.nextReceive?.index == rhs.nextReceive?.index &&
        lhs.nextReceive?.addressHex == rhs.nextReceive?.addressHex &&
        lhs.nextReceive?.publicKeyHex == rhs.nextReceive?.publicKeyHex &&
        lhs.discovered == rhs.discovered
    }
}

@DependencyClient
public struct TongoClient: Sendable {
    public var discover: @Sendable (
        _ mnemonic: String,
        _ starknetAccount: StarknetAccount,
        _ contractAddressHex: String,
        _ provider: StarknetProviderProtocol,
        _ gap: Int
    ) async throws -> TongoDiscoveryResult

    public var balance: @Sendable (
        _ mnemonic: String,
        _ index: Int,
        _ starknetAccount: StarknetAccount,
        _ contractAddressHex: String,
        _ provider: StarknetProviderProtocol
    ) async throws -> TongoAccountState

    public var fund: @Sendable (
        _ mnemonic: String,
        _ index: Int,
        _ starknetAccount: StarknetAccount,
        _ contractAddressHex: String,
        _ provider: StarknetProviderProtocol,
        _ amount: BigInt
    ) async throws -> Felt

    public var transfer: @Sendable (
        _ mnemonic: String,
        _ fromIndex: Int,
        _ starknetAccount: StarknetAccount,
        _ contractAddressHex: String,
        _ provider: StarknetProviderProtocol,
        _ toPublicKeyHex: String,
        _ amount: BigInt
    ) async throws -> Felt

    public var withdraw: @Sendable (
        _ mnemonic: String,
        _ index: Int,
        _ starknetAccount: StarknetAccount,
        _ contractAddressHex: String,
        _ provider: StarknetProviderProtocol,
        _ l1AddressHex: String,
        _ amount: BigInt
    ) async throws -> Felt

    public var rollover: @Sendable (
        _ mnemonic: String,
        _ index: Int,
        _ starknetAccount: StarknetAccount,
        _ contractAddressHex: String,
        _ provider: StarknetProviderProtocol
    ) async throws -> Felt

    public var ragequit: @Sendable (
        _ mnemonic: String,
        _ index: Int,
        _ starknetAccount: StarknetAccount,
        _ contractAddressHex: String,
        _ provider: StarknetProviderProtocol
    ) async throws -> Felt
}

extension DependencyValues {
    public var tongoClient: TongoClient {
        get { self[TongoClient.self] }
        set { self[TongoClient.self] = newValue }
    }
}

private let tongoPathPrefix = "m/44'/5454'/0'/0/"

private func deriveTongoAccount(
    mnemonic: String,
    index: Int,
    starknetAccount: StarknetAccount,
    contractAddressHex: String,
    provider: StarknetProviderProtocol
) throws -> TongoAccount {
    let path = tongoPathPrefix + "\(index)"
    let pkHex = try StarknetHD.starkPrivateKeyHex(mnemonic: mnemonic, path: path)
    return try TongoAccount(
        privateKeyHex: pkHex,
        contractAddressHex: contractAddressHex,
        account: starknetAccount,
        provider: provider
    )
}

private func toState(index: Int, account: TongoAccount) async throws -> TongoAccountState {
    let state = try await account.state()
    return TongoAccountState(
        addressHex: account.contractAddress.toHex(),
        publicKeyHex: pointToHex(account.publicKey),
        balance: state.balance,
        pending: state.pending,
        nonce: state.nonce,
        index: index
    )
}

/// Serialize a ProjectivePoint to uncompressed hex (0x04 + x + y), each 32-byte padded.
private func pointToHex(_ point: ProjectivePoint) -> String {
    let affine = point.toAffine()
    let xHex = pad64(String(affine.x, radix: 16))
    let yHex = pad64(String(affine.y, radix: 16))
    return "0x04" + xHex + yHex
}

private func pad64(_ hex: String) -> String {
    let trimmed = hex.replacingOccurrences(of: "0x", with: "")
    let padded = String(repeating: "0", count: max(0, 64 - trimmed.count)) + trimmed
    return padded
}

/// Parse uncompressed secp-like hex (0x04 + x + y) into ProjectivePoint.
private func pointFromUncompressedHex(_ hex: String) -> ProjectivePoint? {
    let trimmed = hex.lowercased().replacingOccurrences(of: "0x", with: "")
    guard trimmed.hasPrefix("04"), trimmed.count == 130 else { return nil }
    let payload = String(trimmed.dropFirst(2))
    let xStr = String(payload.prefix(64))
    let yStr = String(payload.suffix(64))
    guard let x = BigInt(xStr, radix: 16), let y = BigInt(yStr, radix: 16) else { return nil }
    return ProjectivePoint(x: x, y: y, z: 1)
}

extension TongoClient: DependencyKey {
    public static let liveValue: TongoClient = {
        let impl = TongoClient(
            discover: { mnemonic, starknetAccount, contractHex, provider, gap in
                var lastNonZero: TongoAccountState?
                var zeroRun = 0
                var idx = 0
                var nextReceive: (Int, String, String)? = nil
                var discovered: [TongoAccountState] = []
                while true {
                    let acct = try deriveTongoAccount(
                        mnemonic: mnemonic,
                        index: idx,
                        starknetAccount: starknetAccount,
                        contractAddressHex: contractHex,
                        provider: provider
                    )
                    let state = try await toState(index: idx, account: acct)
                    discovered.append(state)
                    if state.balance == 0 && state.pending == 0 {
                        zeroRun += 1
                        if zeroRun >= gap {
                            nextReceive = (idx - gap + 1, state.addressHex, state.publicKeyHex)
                            break
                        }
                    } else {
                        zeroRun = 0
                        lastNonZero = state
                    }
                    idx += 1
                }
                return TongoDiscoveryResult(active: lastNonZero, nextReceive: nextReceive, discovered: discovered)
            },
            balance: { mnemonic, index, starknetAccount, contractHex, provider in
                let acct = try deriveTongoAccount(
                    mnemonic: mnemonic,
                    index: index,
                    starknetAccount: starknetAccount,
                    contractAddressHex: contractHex,
                    provider: provider
                )
                return try await toState(index: index, account: acct)
            },
            fund: { mnemonic, index, starknetAccount, contractHex, provider, amount in
                let acct = try deriveTongoAccount(
                    mnemonic: mnemonic,
                    index: index,
                    starknetAccount: starknetAccount,
                    contractAddressHex: contractHex,
                    provider: provider
                )
                let op = try await acct.fund(amount: amount)
                return try await op.execute(provider: provider)
            },
            transfer: { mnemonic, fromIndex, starknetAccount, contractHex, provider, toPubKey, amount in
                let sender = try deriveTongoAccount(
                    mnemonic: mnemonic,
                    index: fromIndex,
                    starknetAccount: starknetAccount,
                    contractAddressHex: contractHex,
                    provider: provider
                )
                guard let dest = pointFromUncompressedHex(toPubKey) else {
                    throw TongoClientError.invalidHex(toPubKey)
                }
                let op = try await sender.transfer(to: dest, amount: amount)
                return try await op.execute(provider: provider)
            },
            withdraw: { mnemonic, index, starknetAccount, contractHex, provider, l1Hex, amount in
                let acct = try deriveTongoAccount(
                    mnemonic: mnemonic,
                    index: index,
                    starknetAccount: starknetAccount,
                    contractAddressHex: contractHex,
                    provider: provider
                )
                guard let l1 = Felt(fromHex: l1Hex) else {
                    throw TongoClientError.invalidHex(l1Hex)
                }
                let op = try await acct.withdraw(to: l1, amount: amount)
                return try await op.execute(provider: provider)
            },
            rollover: { mnemonic, index, starknetAccount, contractHex, provider in
                let acct = try deriveTongoAccount(
                    mnemonic: mnemonic,
                    index: index,
                    starknetAccount: starknetAccount,
                    contractAddressHex: contractHex,
                    provider: provider
                )
                let op = try await acct.rollover()
                return try await op.execute(provider: provider)
            },
            ragequit: { _, _, _, _, _ in
                throw TongoClientError.opFailed("Ragequit not supported in current SDK build")
            }
        )
        return impl
    }()

    public static let testValue = TongoClient(
        discover: { _, _, _, _, _ in .init(active: nil, nextReceive: nil, discovered: []) },
        balance: { _, _, _, _, _ in .init(addressHex: "0x", publicKeyHex: "0x", balance: .zero, pending: .zero, nonce: .zero, index: 0) },
        fund: { _, _, _, _, _, _ in .zero },
        transfer: { _, _, _, _, _, _, _ in .zero },
        withdraw: { _, _, _, _, _, _, _ in .zero },
        rollover: { _, _, _, _, _ in .zero },
        ragequit: { _, _, _, _, _ in .zero }
    )
}
