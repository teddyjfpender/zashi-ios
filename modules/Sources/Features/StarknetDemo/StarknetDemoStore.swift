import ComposableArchitecture
import Foundation
@preconcurrency import Starknet
import StarknetWalletClient
import WalletStorage
import BigInt
import TongoClient

public enum StarknetDemoError: Error, Equatable {
    case message(String)
}

private extension StarknetDemoError {
    var message: String {
        switch self {
        case .message(let s): return s
        }
    }
}

public struct StarknetActivity: Equatable, Identifiable {
    public enum ActivityType: String, Equatable {
        case deploy = "Deploy"
        case send = "Sent"
        case receive = "Received"
        case fund = "Funded"
        case withdraw = "Withdrew"
        case transfer = "Transfer"
        case rollover = "Rollover"
    }

    public let id: UUID
    public let type: ActivityType
    public let txHash: String
    public let amount: String?
    public let timestamp: Date
    public let isConfidential: Bool

    public init(type: ActivityType, txHash: String, amount: String? = nil, isConfidential: Bool = false) {
        self.id = UUID()
        self.type = type
        self.txHash = txHash
        self.amount = amount
        self.timestamp = Date()
        self.isConfidential = isConfidential
    }
}

@Reducer
public struct StarknetDemo {
    public init() { }
    
    @ObservableState
    public struct State: Equatable {
        public enum Network: String, CaseIterable, Equatable {
            case sepolia
            case mainnet
        }

        public var mnemonic = ""
        public var derivationPath = "m/44'/9004'/0'/0/0"
        public var classHash = ""
        public var salt = ""
        public var network: Network = .sepolia
        public var derivedAccount: StarknetAccountData?
        public var balanceHex: String = "—"
        public var ethBalanceHex: String = "—"
        public var lastDeployTx: String?
        public var lastTransferTx: String?
        public var transferTo: String = ""
        public var transferAmount: String = ""
        public var fundAmount: String = "1"
        public var tongoTransferTo: String = ""
        public var tongoTransferAmount: String = "1"
        public var tongoWithdrawTo: String = ""
        public var tongoWithdrawAmount: String = "1"
        public var isTransferring = false
        public var showTransferSheet = false
        public var showFundSheet = false
        public var showTongoTransferSheet = false
        public var showWithdrawSheet = false
        public var showTongoReceiveSheet = false
        public var isConfidential = false
        public var isTongoLoading = false
        public var tongoAddress: String = "—"
        public var tongoPublicKey: String = "—"
        public var tongoBalance: BigInt = .zero
        public var tongoPending: BigInt = .zero
        public var tongoNonce: BigInt = .zero
        public var tongoIndex: Int = 0
        public var tongoNextIndex: Int = 1
        public var tongoNextAddress: String = "—"
        public var lastTongoTx: String?
        public var pendingTongoOp: StarknetActivity.ActivityType?
        public var pendingTongoAmount: String?
        public var tongoDerived: [TongoAccountState] = []
        public var tongoSendIndex: Int?
        public var tongoSelectedIndex: Int?
        public var isLoading = false
        public var isDeriving = false
        public var isDeploying = false
        public var error: String?
        public var successMessage: String?
        public var isPolling = false
        public var pollCount = 0
        public var activities: [StarknetActivity] = []

        public init() { }
    }

    public enum Action: Equatable {
        case onAppear
        case setNetwork(State.Network)
        case setTransferTo(String)
        case setTransferAmount(String)
        case setShowTransferSheet(Bool)
        case setFundAmount(String)
        case setShowFundSheet(Bool)
        case setTongoTransferTo(String)
        case setTongoTransferAmount(String)
        case setShowTongoTransferSheet(Bool)
        case setWithdrawTo(String)
        case setWithdrawAmount(String)
        case setShowWithdrawSheet(Bool)
        case setShowTongoReceiveSheet(Bool)
        case setTongoSendIndex(Int)
        case setTongoSelectedIndex(Int)
        case deriveTapped
        case deriveResponse(Result<StarknetAccountData, StarknetDemoError>)
        case balanceTapped
        case balanceResponse(Result<(strk: String, eth: String), StarknetDemoError>)
        case deployTapped
        case deployResponse(Result<String, StarknetDemoError>)
        case transferTapped
        case transferSubmitted
        case transferResponse(Result<String, StarknetDemoError>)
        case clearError
        case accountSwitcherTapped
        // Confidential / Tongo
        case toggleConfidential
        case tongoDiscover
        case tongoDiscoverResponse(Result<TongoDiscoveryResult, StarknetDemoError>)
        case tongoRefresh
        case tongoRefreshResponse(Result<TongoAccountState, StarknetDemoError>)
        case tongoFund(amount: BigInt)
        case tongoTransfer(to: String, amount: BigInt)
        case tongoWithdraw(to: String, amount: BigInt)
        case tongoRollover
        case tongoRagequit
        case tongoTxResponse(Result<String, StarknetDemoError>)
        case tongoDeriveNext
        // Polling & feedback
        case startPolling
        case pollTick
        case stopPolling
        case clearSuccessMessage
        case refreshAll
        case backgroundRefresh

        public static func == (lhs: Action, rhs: Action) -> Bool {
            switch (lhs, rhs) {
            case (.onAppear, .onAppear),
                 (.deriveTapped, .deriveTapped),
                 (.balanceTapped, .balanceTapped),
                 (.deployTapped, .deployTapped),
                 (.transferTapped, .transferTapped),
                 (.transferSubmitted, .transferSubmitted),
                 (.clearError, .clearError),
                 (.accountSwitcherTapped, .accountSwitcherTapped),
                 (.toggleConfidential, .toggleConfidential),
                 (.tongoDiscover, .tongoDiscover),
                 (.tongoRefresh, .tongoRefresh),
                 (.tongoRollover, .tongoRollover),
                 (.tongoRagequit, .tongoRagequit):
                return true
            case (.setNetwork(let a), .setNetwork(let b)):
                return a == b
            case (.setTransferTo(let a), .setTransferTo(let b)):
                return a == b
            case (.setTransferAmount(let a), .setTransferAmount(let b)):
                return a == b
            case (.setShowTransferSheet(let a), .setShowTransferSheet(let b)):
                return a == b
            case (.setFundAmount(let a), .setFundAmount(let b)):
                return a == b
            case (.setShowFundSheet(let a), .setShowFundSheet(let b)):
                return a == b
            case (.setTongoTransferTo(let a), .setTongoTransferTo(let b)):
                return a == b
            case (.setTongoTransferAmount(let a), .setTongoTransferAmount(let b)):
                return a == b
            case (.setShowTongoTransferSheet(let a), .setShowTongoTransferSheet(let b)):
                return a == b
            case (.setWithdrawTo(let a), .setWithdrawTo(let b)):
                return a == b
            case (.setWithdrawAmount(let a), .setWithdrawAmount(let b)):
                return a == b
            case (.setShowWithdrawSheet(let a), .setShowWithdrawSheet(let b)):
                return a == b
            case (.setShowTongoReceiveSheet(let a), .setShowTongoReceiveSheet(let b)):
                return a == b
            case (.setTongoSendIndex(let a), .setTongoSendIndex(let b)):
                return a == b
            case (.setTongoSelectedIndex(let a), .setTongoSelectedIndex(let b)):
                return a == b
            case (.deriveResponse(let a), .deriveResponse(let b)):
                return a == b
            case (.balanceResponse(let a), .balanceResponse(let b)):
                switch (a, b) {
                case (.success(let l), .success(let r)):
                    return l.strk == r.strk && l.eth == r.eth
                case (.failure(let l), .failure(let r)):
                    return l == r
                default:
                    return false
                }
            case (.deployResponse(let a), .deployResponse(let b)):
                return a == b
            case (.transferResponse(let a), .transferResponse(let b)):
                switch (a, b) {
                case (.success(let l), .success(let r)):
                    return l == r
                case (.failure(let l), .failure(let r)):
                    return l == r
                default:
                    return false
                }
            case (.tongoDiscoverResponse(let a), .tongoDiscoverResponse(let b)):
                switch (a, b) {
                case (.success(let l), .success(let r)):
                    return l == r
                case (.failure(let l), .failure(let r)):
                    return l == r
                default:
                    return false
                }
                case (.tongoRefreshResponse(let a), .tongoRefreshResponse(let b)):
                    switch (a, b) {
                    case (.success(let l), .success(let r)):
                        return l == r
                    case (.failure, .failure):
                        return true
                    default:
                        return false
                    }
            case (.tongoTxResponse(let a), .tongoTxResponse(let b)):
                switch (a, b) {
                case (.success(let l), .success(let r)): return l == r
                case (.failure, .failure): return true
                default: return false
                }
            case (.tongoDeriveNext, .tongoDeriveNext):
                return true
            case (.startPolling, .startPolling),
                 (.pollTick, .pollTick),
                 (.stopPolling, .stopPolling),
                 (.clearSuccessMessage, .clearSuccessMessage),
                 (.refreshAll, .refreshAll),
                 (.backgroundRefresh, .backgroundRefresh):
                return true
            default:
                return false
            }
        }
    }
    
    @Dependency(\.starknetWalletClient) var starknetWalletClient
    @Dependency(\.walletStorage) var walletStorage
    @Dependency(\.tongoClient) var tongoClient
    @Dependency(\.continuousClock) var clock

    private enum CancelID { case polling }
    
    public var body: some Reducer<State, Action> {
        Reduce { state, action in
            switch action {
            case .accountSwitcherTapped:
                return .none

            case .setNetwork(let net):
                state.network = net
                return .send(.balanceTapped)

            case .setTransferTo(let to):
                state.transferTo = to
                return .none

            case .setTransferAmount(let amt):
                state.transferAmount = amt
                return .none

            case .setShowTransferSheet(let value):
                state.showTransferSheet = value
                return .none
            case .setFundAmount(let value):
                state.fundAmount = value
                return .none
            case .setShowFundSheet(let value):
                state.showFundSheet = value
                return .none
            case .setTongoTransferTo(let value):
                state.tongoTransferTo = value
                return .none
            case .setTongoTransferAmount(let value):
                state.tongoTransferAmount = value
                return .none
            case .setShowTongoTransferSheet(let value):
                state.showTongoTransferSheet = value
                return .none
            case .setWithdrawTo(let value):
                state.tongoWithdrawTo = value
                return .none
            case .setWithdrawAmount(let value):
                state.tongoWithdrawAmount = value
                return .none
            case .setShowWithdrawSheet(let value):
                state.showWithdrawSheet = value
                return .none
            case .setShowTongoReceiveSheet(let value):
                state.showTongoReceiveSheet = value
                return .none
            case .setTongoSendIndex(let value):
                state.tongoSendIndex = value
                state.tongoSelectedIndex = value
                return .send(.tongoRefresh)
            case .setTongoSelectedIndex(let value):
                state.tongoSelectedIndex = value
                state.tongoSendIndex = value
                state.tongoIndex = value
                return .send(.tongoRefresh)
                
            case .onAppear:
                if state.mnemonic.isEmpty, let stored = try? walletStorage.exportWallet() {
                    state.mnemonic = stored.seedPhrase.value()
                }
                if state.classHash.isEmpty {
                    state.classHash = "0x05b4b537eaa2399e3aa99c4e2e0208ebd6c71bc1467938cd52c798c601e43564"
                }
                if state.derivationPath.isEmpty {
                    state.derivationPath = "m/44'/9004'/0'/0/0"
                }
                state.error = nil

                guard state.derivedAccount == nil else {
                    return .send(.balanceTapped)
                }

                return deriveEffect(state: &state)

            case .deriveTapped:
                state.error = nil
                return deriveEffect(state: &state)
                
            case .deriveResponse(.success(let account)):
                state.isDeriving = false
                state.derivedAccount = account
                state.balanceHex = "—"
                return .send(.balanceTapped)
                
            case .deriveResponse(.failure(let error)):
                state.isDeriving = false
                state.error = "Derivation failed: \(error.message)"
                return .none

            case .balanceTapped:
                guard let account = state.derivedAccount else { return .none }
                // Only show loading indicator if not background polling
                if !state.isPolling {
                    state.isLoading = true
                }
                state.error = nil
                let network = state.network == .mainnet ? starknetWalletClient.mainnet : starknetWalletClient.sepolia
                return .run { send in
                    do {
                        let balances = try await starknetWalletClient.balance(account, network)
                        await send(.balanceResponse(.success(balances)))
                    } catch {
                        await send(.balanceResponse(.failure(.message(error.localizedDescription))))
                        #if DEBUG
                        print("⚠️ Starknet balance error: \(error)")
                        #endif
                    }
                }
                .cancellable(id: state.derivationPath) // stable id per account
                
            case .balanceResponse(.success(let hexes)):
                state.isLoading = false
                state.balanceHex = hexes.strk
                state.ethBalanceHex = hexes.eth
                return .none
                
            case .balanceResponse(.failure(let error)):
                state.isLoading = false
                state.error = "Balance failed: \(error.message)"
                return .none
                
            case .deployTapped:
                guard let account = state.derivedAccount else {
                    state.error = "No account to deploy"
                    return .none
                }
                state.isDeploying = true
                state.error = nil
                state.lastDeployTx = nil
                let network = state.network == .mainnet ? starknetWalletClient.mainnet : starknetWalletClient.sepolia
                return .run { send in
                    do {
                        let hash = try await starknetWalletClient.deployAccount(account, network)
                        await send(.deployResponse(.success(hash.toHex())))
                    } catch {
                        await send(.deployResponse(.failure(.message(error.localizedDescription))))
                    }
                }
                
            case .deployResponse(.success(let txHash)):
                state.isDeploying = false
                state.lastDeployTx = txHash
                state.successMessage = "Account deployed!"
                state.activities.insert(StarknetActivity(type: .deploy, txHash: txHash), at: 0)
                return .concatenate(.send(.balanceTapped), .send(.startPolling))
            
            case .deployResponse(.failure(let error)):
                state.isDeploying = false
                state.error = "Deploy failed: \(error.message)"
                return .none

            case .transferTapped:
                state.showTransferSheet = true
                state.error = nil
                return .none

            case .transferSubmitted:
                guard let account = state.derivedAccount else {
                    state.error = "No account available"
                    return .none
                }
                let to = state.transferTo.trimmingCharacters(in: .whitespacesAndNewlines)
                let amountStr = state.transferAmount.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !to.isEmpty else {
                    state.error = "Missing destination address"
                    return .none
                }
                guard let amountDecimal = Decimal(string: amountStr), amountDecimal > 0 else {
                    state.error = "Invalid amount"
                    return .none
                }
                state.isTransferring = true
                state.error = nil
                state.lastTransferTx = nil
                let network = state.network == .mainnet ? starknetWalletClient.mainnet : starknetWalletClient.sepolia
                let scaled = (amountDecimal as NSDecimalNumber).multiplying(byPowerOf10: 18)
                guard let amountBig = BigUInt(scaled.stringValue) else {
                    state.error = "Unable to scale amount"
                    state.isTransferring = false
                    return .none
                }
                let amountHex = "0x" + String(amountBig, radix: 16)
                return .run { send in
                    do {
                        let hash = try await starknetWalletClient.transfer(account, to, amountHex, network)
                        await send(.transferResponse(.success(hash.toHex())))
                    } catch {
                        await send(.transferResponse(.failure(.message(error.localizedDescription))))
                    }
                }

            case .transferResponse(.success(let txHash)):
                state.isTransferring = false
                state.lastTransferTx = txHash
                state.showTransferSheet = false
                state.successMessage = "Transfer sent!"
                state.activities.insert(StarknetActivity(type: .send, txHash: txHash, amount: "\(state.transferAmount) STRK"), at: 0)
                return .concatenate(.send(.balanceTapped), .send(.startPolling))

            case .transferResponse(.failure(let error)):
                state.isTransferring = false
                state.error = "Transfer failed: \(error)"
                return .none
            
            case .clearError:
                state.isDeriving = false
                state.isLoading = false
                state.error = nil
                return .none

            case .toggleConfidential:
                state.isConfidential.toggle()
                return state.isConfidential ? .send(.tongoDiscover) : .none

            case .tongoDiscover:
                guard let account = state.derivedAccount else { return .none }
                state.isTongoLoading = true
                state.error = nil
                return tongoDiscoverEffect(state: &state, starknet: account)

            case .tongoDiscoverResponse(.success(let result)):
                state.isTongoLoading = false
                state.tongoDerived = result.discovered
                if let active = result.active {
                state.tongoAddress = active.addressHex
                state.tongoPublicKey = active.publicKeyHex
                state.tongoBalance = active.balance
                state.tongoPending = active.pending
                state.tongoNonce = active.nonce
                state.tongoIndex = active.index
                if state.tongoSendIndex == nil { state.tongoSendIndex = active.index }
                if state.tongoSelectedIndex == nil { state.tongoSelectedIndex = active.index }
            }
            if let next = result.nextReceive {
                state.tongoNextIndex = next.index
                state.tongoNextAddress = next.publicKeyHex
            }
                return .none

            case .tongoDiscoverResponse(.failure(let error)):
                state.isTongoLoading = false
                state.error = "Tongo discover failed: \(error.message)"
                return .none

            case .tongoRefresh:
                guard let account = state.derivedAccount else { return .none }
                // Only show loading indicator if not background polling
                if !state.isPolling {
                    state.isTongoLoading = true
                }
                state.error = nil
                return tongoRefreshEffect(state: &state, starknet: account)

            case .tongoRefreshResponse(.success(let res)):
                state.isTongoLoading = false
                state.tongoAddress = res.addressHex
                state.tongoPublicKey = res.publicKeyHex
                state.tongoBalance = res.balance
                state.tongoPending = res.pending
                state.tongoNonce = res.nonce
                state.tongoIndex = res.index
                // Update existing entry or append new one
                if let idx = state.tongoDerived.firstIndex(where: { $0.index == res.index }) {
                    state.tongoDerived[idx] = res
                } else {
                    state.tongoDerived.append(res)
                }
                state.tongoNextIndex = res.index + 1
                state.tongoNextAddress = "—"
                if state.tongoSendIndex == nil { state.tongoSendIndex = res.index }
                if state.tongoSelectedIndex == nil { state.tongoSelectedIndex = res.index }
                return .none

            case .tongoRefreshResponse(.failure(let err)):
                state.isTongoLoading = false
                state.error = "Tongo refresh failed: \(err.message)"
                return .none

            case .tongoFund(let amount):
                guard let account = state.derivedAccount else { return .none }
                state.isTongoLoading = true
                state.lastTongoTx = nil
                state.pendingTongoOp = .fund
                state.pendingTongoAmount = "\(amount)"
                return tongoOpEffect(state: &state, op: .fund(amount), starknet: account)

            case .tongoTransfer(let to, let amount):
                guard let account = state.derivedAccount else { return .none }
                state.isTongoLoading = true
                state.lastTongoTx = nil
                state.pendingTongoOp = .transfer
                state.pendingTongoAmount = "\(amount)"
                return tongoOpEffect(state: &state, op: .transfer(to: to, amount: amount), starknet: account, overrideIndex: state.tongoSendIndex)

            case .tongoWithdraw(let to, let amount):
                guard let account = state.derivedAccount else { return .none }
                state.isTongoLoading = true
                state.lastTongoTx = nil
                state.pendingTongoOp = .withdraw
                state.pendingTongoAmount = "\(amount)"
                return tongoOpEffect(state: &state, op: .withdraw(to: to, amount: amount), starknet: account)

            case .tongoRollover:
                guard let account = state.derivedAccount else { return .none }
                state.isTongoLoading = true
                state.lastTongoTx = nil
                state.pendingTongoOp = .rollover
                state.pendingTongoAmount = nil
                return tongoOpEffect(state: &state, op: .rollover, starknet: account)

            case .tongoRagequit:
                guard let account = state.derivedAccount else { return .none }
                state.isTongoLoading = true
                state.lastTongoTx = nil
                state.pendingTongoOp = nil
                state.pendingTongoAmount = nil
                return tongoOpEffect(state: &state, op: .ragequit, starknet: account)

            case .tongoTxResponse(.success(let hash)):
                state.isTongoLoading = false
                state.lastTongoTx = hash
                state.showFundSheet = false
                state.showTongoTransferSheet = false
                state.showWithdrawSheet = false
                state.successMessage = "Transaction submitted!"
                // Record activity
                if let opType = state.pendingTongoOp {
                    let amountStr = state.pendingTongoAmount.map { "\($0) STRK" }
                    state.activities.insert(StarknetActivity(type: opType, txHash: hash, amount: amountStr, isConfidential: true), at: 0)
                }
                state.pendingTongoOp = nil
                state.pendingTongoAmount = nil
                return .concatenate(.send(.tongoRefresh), .send(.balanceTapped), .send(.startPolling))

            case .tongoTxResponse(.failure(let err)):
                state.isTongoLoading = false
                state.error = "Tongo operation failed: \(err.message)"
                return .none

            case .tongoDeriveNext:
                guard let account = state.derivedAccount else { return .none }
                state.isTongoLoading = true
                state.error = nil
                return tongoNextAddressEffect(state: &state, starknet: account)

            case .startPolling:
                guard !state.isPolling else { return .none }
                state.isPolling = true
                state.pollCount = 0
                // Initial delay before first poll to let transaction propagate
                return .run { send in
                    try? await clock.sleep(for: .seconds(2))
                    for await _ in clock.timer(interval: .seconds(4)) {
                        await send(.pollTick)
                    }
                }
                .cancellable(id: CancelID.polling, cancelInFlight: true)

            case .pollTick:
                state.pollCount += 1
                if state.pollCount >= 3 {
                    return .send(.stopPolling)
                }
                // Silent background refresh - don't trigger loading states
                return .send(.backgroundRefresh)

            case .stopPolling:
                state.isPolling = false
                state.pollCount = 0
                state.successMessage = nil // Clear success message when polling ends
                return .cancel(id: CancelID.polling)

            case .clearSuccessMessage:
                state.successMessage = nil
                return .none

            case .refreshAll:
                // User-triggered refresh - shows loading states
                if state.isConfidential {
                    return .concatenate(.send(.tongoDiscover), .send(.balanceTapped))
                } else {
                    return .send(.balanceTapped)
                }

            case .backgroundRefresh:
                // Silent refresh during polling - no loading states, just update data
                guard let account = state.derivedAccount else { return .none }
                let network = state.network == .mainnet ? starknetWalletClient.mainnet : starknetWalletClient.sepolia
                if state.isConfidential {
                    return .run { send in
                        // Silently fetch balances without triggering loading UI
                        async let starkBalance: Void = {
                            if let balances = try? await starknetWalletClient.balance(account, network) {
                                await send(.balanceResponse(.success(balances)))
                            }
                        }()
                        async let tongoBalance: Void = {
                            await send(.tongoRefresh)
                        }()
                        _ = await (starkBalance, tongoBalance)
                    }
                } else {
                    return .run { send in
                        if let balances = try? await starknetWalletClient.balance(account, network) {
                            await send(.balanceResponse(.success(balances)))
                        }
                    }
                }
            }
        }
    }
}

private extension StarknetDemo {
    func deriveEffect(state: inout State) -> Effect<Action> {
        let trimmedMnemonic = state.mnemonic.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedClassHash = state.classHash.trimmingCharacters(in: .whitespacesAndNewlines)
        
        guard !trimmedMnemonic.isEmpty else {
            state.error = "Missing mnemonic"
            return .none
        }
        guard !trimmedClassHash.isEmpty else {
            state.error = "Missing account class hash"
            return .none
        }
        
        state.isDeriving = true
        state.isLoading = false
        state.derivedAccount = nil
        let mnemonic = trimmedMnemonic
        let path = state.derivationPath.isEmpty ? "m/44'/9004'/0'/0/0" : state.derivationPath
        let classHash = trimmedClassHash
        let trimmedSalt = state.salt.trimmingCharacters(in: .whitespacesAndNewlines)
        let salt = trimmedSalt.isEmpty ? nil : trimmedSalt

        return .run { send in
            do {
                let account = try starknetWalletClient.deriveAccount(
                    mnemonic,
                    "",
                    path,
                    classHash,
                    salt
                )
                await send(.deriveResponse(.success(account)))
            } catch {
                await send(.deriveResponse(.failure(.message(error.localizedDescription))))
            }
        }
        .cancellable(id: "starknet-derive", cancelInFlight: true)
    }
}

private extension StarknetDemo {
    enum TongoOp {
        case fund(BigInt)
        case transfer(to: String, amount: BigInt)
        case withdraw(to: String, amount: BigInt)
        case rollover
        case ragequit
    }

    func tongoDiscoverEffect(state: inout State, starknet: StarknetAccountData) -> Effect<Action> {
        let mnemonic = state.mnemonic
        let contract = "0x00b4cca30f0f641e01140c1c388f55641f1c3fe5515484e622b6cb91d8cee585"
        return .run { send in
            do {
                let (snAccount, provider) = try makeStarknetAccount(from: starknet)
                let res = try await tongoClient.discover(mnemonic, snAccount, contract, provider, 2)
                await send(.tongoDiscoverResponse(.success(res)))
            } catch {
                await send(.tongoDiscoverResponse(.failure(.message(error.localizedDescription))))
            }
        }
    }

    func tongoRefreshEffect(state: inout State, starknet: StarknetAccountData) -> Effect<Action> {
        let mnemonic = state.mnemonic
        let contract = "0x00b4cca30f0f641e01140c1c388f55641f1c3fe5515484e622b6cb91d8cee585"
        let idx = state.tongoIndex
        return .run { send in
            do {
                let (snAccount, provider) = try makeStarknetAccount(from: starknet)
                let res = try await tongoClient.balance(mnemonic, idx, snAccount, contract, provider)
                await send(.tongoRefreshResponse(.success(res)))
            } catch {
                await send(.tongoRefreshResponse(.failure(.message(error.localizedDescription))))
            }
        }
    }

    func tongoOpEffect(state: inout State, op: TongoOp, starknet: StarknetAccountData, overrideIndex: Int? = nil) -> Effect<Action> {
        let mnemonic = state.mnemonic
        let contract = "0x00b4cca30f0f641e01140c1c388f55641f1c3fe5515484e622b6cb91d8cee585"
        let idx: Int = {
            if let overrideIndex { return overrideIndex }
            if let selected = state.tongoSelectedIndex { return selected }
            if let sendIdx = state.tongoSendIndex { return sendIdx }
            return state.tongoIndex
        }()
        return .run { send in
            do {
                let (snAccount, provider) = try makeStarknetAccount(from: starknet)
                let hash: Felt
                switch op {
                case .fund(let amt):
                    hash = try await tongoClient.fund(mnemonic, idx, snAccount, contract, provider, amt)
                case .transfer(let to, let amt):
                    hash = try await tongoClient.transfer(mnemonic, idx, snAccount, contract, provider, to, amt)
                case .withdraw(let to, let amt):
                    hash = try await tongoClient.withdraw(mnemonic, idx, snAccount, contract, provider, to, amt)
                case .rollover:
                    hash = try await tongoClient.rollover(mnemonic, idx, snAccount, contract, provider)
                case .ragequit:
                    hash = try await tongoClient.ragequit(mnemonic, idx, snAccount, contract, provider)
                }
                await send(.tongoTxResponse(.success(hash.toHex())))
            } catch {
                await send(.tongoTxResponse(.failure(.message(error.localizedDescription))))
            }
        }
    }

    func tongoNextAddressEffect(state: inout State, starknet: StarknetAccountData) -> Effect<Action> {
        let mnemonic = state.mnemonic
        let contract = "0x00b4cca30f0f641e01140c1c388f55641f1c3fe5515484e622b6cb91d8cee585"
        let nextIdx = state.tongoNextIndex
        return .run { send in
            do {
                let (snAccount, provider) = try makeStarknetAccount(from: starknet)
                let res = try await tongoClient.balance(mnemonic, nextIdx, snAccount, contract, provider)
                await send(.tongoRefreshResponse(.success(res)))
            } catch {
                await send(.tongoRefreshResponse(.failure(.message(error.localizedDescription))))
            }
        }
    }

    func makeStarknetAccount(from data: StarknetAccountData) throws -> (StarknetAccount, StarknetProviderProtocol) {
        guard
            let address = Felt(fromHex: data.addressHex),
            let pk = Felt(fromHex: data.privateKeyHex)
        else { throw StarknetWalletClientError.invalidHex("starknet account") }

        let provider = StarknetProvider(url: URL(string: "https://starknet-sepolia.g.alchemy.com/starknet/version/rpc/v0_9/B-Gw-B-hV805x00WY6hXRJc3OMqU-zxQ")!)
        let signer = StarkCurveSigner(privateKey: pk)!
        let account = StarknetAccount(
            address: address,
            signer: signer,
            provider: provider,
            chainId: StarknetChainId.sepolia,
            cairoVersion: .one
        )
        return (account, provider)
    }
}
