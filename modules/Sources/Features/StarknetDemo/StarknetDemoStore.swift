import ComposableArchitecture
import Foundation
@preconcurrency import Starknet
import StarknetWalletClient
import WalletStorage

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
        public var isLoading = false
        public var isDeriving = false
        public var isDeploying = false
        public var error: String?

        public init() { }
    }

    public enum Action: BindableAction, Equatable {
        case onAppear
        case binding(BindingAction<State>)
        case deriveTapped
        case deriveResponse(Result<StarknetAccountData, String>)
        case balanceTapped
        case balanceResponse(Result<(strk: String, eth: String), String>)
        case deployTapped
        case deployResponse(Result<String, String>)
        case clearError
        case accountSwitcherTapped

        public static func == (lhs: Action, rhs: Action) -> Bool {
            switch (lhs, rhs) {
            case (.onAppear, .onAppear),
                 (.deriveTapped, .deriveTapped),
                 (.balanceTapped, .balanceTapped),
                 (.deployTapped, .deployTapped),
                 (.clearError, .clearError),
                 (.accountSwitcherTapped, .accountSwitcherTapped):
                return true
            case (.binding(let a), .binding(let b)):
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
            default:
                return false
            }
        }
    }
    
    @Dependency(\.starknetWalletClient) var starknetWalletClient
    @Dependency(\.walletStorage) var walletStorage
    
    public var body: some Reducer<State, Action> {
        BindingReducer()
        
        Reduce { state, action in
            switch action {
            case .accountSwitcherTapped:
                return .none
                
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

            case .binding:
                return .none
                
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
                state.error = "Derivation failed: \(error)"
                return .none

            case .balanceTapped:
                guard let account = state.derivedAccount else { return .none }
                state.isLoading = true
                state.error = nil
                let network = state.network == .mainnet ? starknetWalletClient.mainnet : starknetWalletClient.sepolia
                return .run { send in
                    do {
                        let balances = try await starknetWalletClient.balance(account, network)
                        await send(.balanceResponse(.success(balances)))
                    } catch {
                        await send(.balanceResponse(.failure(error.localizedDescription)))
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
                state.error = "Balance failed: \(error)"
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
                        await send(.deployResponse(.failure(error.localizedDescription)))
                    }
                }
                
            case .deployResponse(.success(let txHash)):
                state.isDeploying = false
                state.lastDeployTx = txHash
                return .send(.balanceTapped)
            
            case .deployResponse(.failure(let error)):
                state.isDeploying = false
                state.error = "Deploy failed: \(error)"
                return .none

            case .clearError:
                state.isDeriving = false
                state.isLoading = false
                state.error = nil
                return .none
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
                await send(.deriveResponse(.failure(error.localizedDescription)))
            }
        }
        .cancellable(id: "starknet-derive", cancelInFlight: true)
    }
}
