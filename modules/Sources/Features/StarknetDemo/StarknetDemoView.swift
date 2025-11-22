import SwiftUI
import ComposableArchitecture
import StarknetWalletClient

public struct StarknetDemoView: View {
    @Perception.Bindable var store: StoreOf<StarknetDemo>
    
    public init(store: StoreOf<StarknetDemo>) {
        self.store = store
    }
    
    public var body: some View {
        WithPerceptionTracking {
            Form {
                Section("Mnemonic") {
                    TextField("mnemonic", text: $store.mnemonic)
                        .textInputAutocapitalization(.none)
                        .autocorrectionDisabled()
                }
                
                Section("Derivation") {
                    TextField("Derivation path", text: $store.derivationPath)
                        .textInputAutocapitalization(.none)
                        .autocorrectionDisabled()
                    TextField("Account class hash (0x…)", text: $store.classHash)
                        .textInputAutocapitalization(.none)
                        .autocorrectionDisabled()
                    TextField("Salt (optional 0x…)", text: $store.salt)
                        .textInputAutocapitalization(.none)
                        .autocorrectionDisabled()
                }
                
                Section("Network") {
                    Picker("Network", selection: $store.network) {
                        ForEach(StarknetDemo.State.Network.allCases, id: \.self) { net in
                            Text(net.rawValue.capitalized).tag(net)
                        }
                    }
                    .pickerStyle(.segmented)
                }
                
                Section {
                    Button("Derive account") {
                        store.send(.deriveTapped)
                    }
                    .disabled(store.mnemonic.isEmpty || store.classHash.isEmpty)
                }
                
                if let account = store.derivedAccount {
                    Section("Derived account") {
                        LabeledContent("Public key", value: account.publicKeyHex)
                        LabeledContent("Address", value: account.addressHex)
                        LabeledContent("Class hash", value: account.classHashHex)
                        if !account.constructorCalldata.isEmpty {
                            LabeledContent("Calldata", value: account.constructorCalldata.joined(separator: ", "))
                        }
                    }
                    
                    Section("Balance") {
                        HStack {
                            Text("Balance (hex)")
                            Spacer()
                            if store.isLoading {
                                ProgressView()
                            } else {
                                Text(store.balanceHex)
                            }
                        }
                        
                        Button("Refresh balance") {
                            store.send(.balanceTapped)
                        }
                    }
                }
                
                if let error = store.error {
                    Section("Error") {
                        Text(error)
                            .foregroundColor(.red)
                        Button("Clear") {
                            store.send(.clearError)
                        }
                    }
                }
            }
            .navigationTitle("Starknet Demo")
            .task {
                store.send(.onAppear)
            }
        }
    }
}

#Preview {
    NavigationView {
        StarknetDemoView(
            store: Store(
                initialState: StarknetDemo.State()
            ) {
                StarknetDemo()
            }
        )
    }
}
