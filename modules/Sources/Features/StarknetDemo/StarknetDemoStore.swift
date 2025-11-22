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
        public var isLoading = false
        public var error: String?

        public init() { }
    }

    public enum Action: BindableAction, Equatable {
        case onAppear
        case binding(BindingAction<State>)
        case deriveTapped
        case balanceTapped
        case balanceResponse(TaskResult<Felt>)
        case clearError
    }
    
    @Dependency(\.starknetWalletClient) var starknetWalletClient
    @Dependency(\.walletStorage) var walletStorage
    
    public var body: some Reducer<State, Action> {
        BindingReducer()
        
        Reduce { state, action in
            switch action {
            case .onAppear:
                if state.derivedAccount != nil {
                    return .send(.balanceTapped)
                }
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
                do {
                    let account = try starknetWalletClient.deriveAccount(
                        state.mnemonic,
                        "",
                        state.derivationPath,
                        state.classHash,
                        state.salt.isEmpty ? nil : state.salt
                    )
                    state.derivedAccount = account
                    state.balanceHex = "—"
                    return .send(.balanceTapped)
                } catch {
                    state.error = "Derivation failed: \(error)"
                    return .none
                }

            case .binding:
                return .none
                
            case .deriveTapped:
                state.error = nil
                do {
                    let account = try starknetWalletClient.deriveAccount(
                        state.mnemonic,
                        "",
                        state.derivationPath,
                        state.classHash,
                        state.salt.isEmpty ? nil : state.salt
                    )
                    state.derivedAccount = account
                    state.balanceHex = "—"
                } catch {
                    state.error = "Derivation failed: \(error)"
                }
                return .none
                
            case .balanceTapped:
                guard let account = state.derivedAccount else { return .none }
                state.isLoading = true
                state.error = nil
                let network = state.network == .mainnet ? starknetWalletClient.mainnet : starknetWalletClient.sepolia
                return .run { send in
                    await send(
                        .balanceResponse(
                            TaskResult {
                                try await starknetWalletClient.balance(account, network)
                            }
                        )
                    )
                }
                .cancellable(id: state.derivationPath) // stable id per account
                
            case .balanceResponse(.success(let felt)):
                state.isLoading = false
                state.balanceHex = felt.toHex()
                return .none
                
            case .balanceResponse(.failure(let error)):
                state.isLoading = false
                state.error = "Balance failed: \(error)"
                return .none
                
            case .clearError:
                state.error = nil
                return .none
            }
        }
    }
}
