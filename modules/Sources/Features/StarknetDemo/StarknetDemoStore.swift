import ComposableArchitecture
import Foundation
@preconcurrency import Starknet
import StarknetWalletClient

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
        case binding(BindingAction<State>)
        case deriveTapped
        case balanceTapped
        case balanceResponse(TaskResult<Felt>)
        case clearError
    }
    
    @Dependency(\.starknetWalletClient) var starknetWalletClient
    
    public var body: some Reducer<State, Action> {
        BindingReducer()
        
        Reduce { state, action in
            switch action {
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
