#if os(iOS)
import SwiftUI
import ComposableArchitecture
import StarknetWalletClient
@preconcurrency import Starknet
import Generated
import UIComponents
import Utils
import BigInt
#if canImport(UIKit)
import UIKit
#endif

public struct StarknetDemoView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    @Perception.Bindable var store: StoreOf<StarknetDemo>
    @State private var showReceiveSheet = false
    
    public init(store: StoreOf<StarknetDemo>) {
        self.store = store
    }
    
    public var body: some View {
        WithPerceptionTracking {
            ScrollView {
                VStack(spacing: 0) {
                    topBar
                        .padding(.top, 12)
                        .screenHorizontalPadding()
                    
                    header
                        .screenHorizontalPadding()
                        .padding(.top, 4)
                    
                    balanceSection
                        .padding(.top, 12)
                        .screenHorizontalPadding()
                    
                    buttonsRow
                        .padding(.top, 24)
                        .screenHorizontalPadding()
                    
                    VStack(spacing: 16) {
                        placeholder
                        
                        accountCard
                        
                        if let error = store.error {
                            errorCard(error)
                        }
                    }
                    .padding(.vertical, 24)
                    .screenHorizontalPadding()
                }
            }
            .applyScreenBackground()
            .navigationBarHidden(true)
            .onChange(of: store.network) { _ in store.send(.balanceTapped) }
            .task {
                store.send(.onAppear)
            }
        }
    }
    
    // MARK: - Sections
    private var topBar: some View {
        HStack {
            Button {
                store.send(.accountSwitcherTapped)
            } label: {
                HStack(spacing: 8) {
                    Asset.Assets.Icons.zashiLogoSq.image
                        .resizable()
                        .frame(width: 22, height: 22)
                        .clipShape(Circle())
                    Text("zashi")
                        .zFont(.semiBold, size: 16, style: Design.Text.primary)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(Design.Text.secondary.color(colorScheme))
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(Design.Surfaces.bgPrimary.color(colorScheme))
                        .shadow(color: .black.opacity(0.06), radius: 8, x: 0, y: 4)
                }
            }
            
            Spacer()
            
            HStack(spacing: 12) {
                CapsuleIconButton(image: Asset.Assets.eyeOn.image) {
                    store.send(.toggleConfidential)
                }
                CapsuleIconButton(image: Image(systemName: "gearshape")) {
                    // placeholder for settings
                }
            }
        }
    }
    
    private var header: some View {
        EmptyView()
    }
    
    private var balanceSection: some View {
        VStack(spacing: 4) {
            if store.isConfidential, !store.tongoDerived.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(store.tongoDerived.sorted(by: { $0.index < $1.index }), id: \.index) { acc in
                            Button {
                                store.send(.setTongoSelectedIndex(acc.index))
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Acct \(acc.index)")
                                        .zFont(.medium, size: 12, style: Design.Text.secondary)
                                    Text("Bal \(acc.balance.description)")
                                        .zFont(.medium, size: 12, style: Design.Text.primary)
                                }
                                .padding(10)
                                .frame(maxWidth: .infinity)
                                .background {
                                    RoundedRectangle(cornerRadius: 14)
                                        .fill((store.tongoSelectedIndex ?? store.tongoIndex) == acc.index ? Design.Surfaces.bgSecondary.color(colorScheme) : Design.Surfaces.bgPrimary.color(colorScheme))
                                }
                            }
                        }
                    }
                }
                .frame(height: 56)
                .padding(.bottom, 8)
            }

            Text(displayBalance())
                .zFont(.semiBold, size: 44, style: Design.Text.primary)
                .redacted(reason: store.isLoading ? .placeholder : [])
            
            Text(store.network == .mainnet ? "STRK · Mainnet" : "STRK · Sepolia")
                .zFont(.medium, size: 14, style: Design.Text.secondary)
            
            if let eth = ethBalanceDisplay() {
                Text("ETH: \(eth)")
                    .zFont(.medium, size: 12, style: Design.Text.secondary)
            }
            
            if store.isConfidential {
                VStack(spacing: 2) {
                    Text("Tongo balance: \(store.tongoBalance.description)")
                        .zFont(.medium, size: 12, style: Design.Text.secondary)
                    Text("Pending: \(store.tongoPending.description)")
                        .zFont(.medium, size: 12, style: Design.Text.secondary)
                    if store.isTongoLoading {
                        ProgressView().scaleEffect(0.7)
                    }
                }
            }
        }
    }
    
    private var buttonsRow: some View {
        let content: AnyView
        if store.isConfidential {
            let cols = Array(repeating: GridItem(.flexible(), spacing: 12), count: 3)
            content = AnyView(
                LazyVGrid(columns: cols, spacing: 12) {
                    homeButton("Fund", icon: Asset.Assets.Icons.received.image, isLoading: store.isTongoLoading, disabled: store.isTongoLoading || store.derivedAccount == nil) {
                        store.send(.setShowFundSheet(true))
                    }
                    homeButton("Receive", icon: Asset.Assets.Icons.received.image, isLoading: false, disabled: store.isTongoLoading || store.derivedAccount == nil) {
                        store.send(.tongoDiscover)
                        store.send(.setShowTongoReceiveSheet(true))
                    }
                    homeButton("Transfer", icon: Asset.Assets.Icons.sent.image, isLoading: store.isTongoLoading, disabled: store.isTongoLoading || store.derivedAccount == nil) {
                        store.send(.setShowTongoTransferSheet(true))
                    }
                    homeButton("Withdraw", icon: Asset.Assets.Icons.pay.image, isLoading: store.isTongoLoading, disabled: store.isTongoLoading || store.derivedAccount == nil) {
                        store.send(.setShowWithdrawSheet(true))
                    }
                    homeButton("Rollover", icon: Asset.Assets.Icons.refreshSingleCCW.image, isLoading: store.isTongoLoading, disabled: store.isTongoLoading || store.derivedAccount == nil) {
                        store.send(.tongoRollover)
                    }
                    homeButton("Ragequit", icon: Asset.Assets.Icons.dotsMenu.image, isLoading: store.isTongoLoading, disabled: store.isTongoLoading || store.derivedAccount == nil) {
                        store.send(.tongoRagequit)
                    }
                }
            )
        } else {
            content = AnyView(
                HStack {
                    homeButton(L10n.Tabs.receive, icon: Asset.Assets.Icons.received.image) {
                        showReceiveSheet = true
                    }
                    Spacer(minLength: 8)
                    homeButton("Deploy", icon: Asset.Assets.Icons.sent.image, isLoading: store.isDeploying, disabled: store.isDeploying || store.derivedAccount == nil) {
                        store.send(.deployTapped)
                    }
                    Spacer(minLength: 8)
                    homeButton("Refresh", icon: Asset.Assets.Icons.refreshSingleCCW.image, isLoading: store.isLoading, disabled: store.isLoading || store.derivedAccount == nil) {
                        store.send(.balanceTapped)
                    }
                    Spacer(minLength: 8)
                    homeButton("Transfer", icon: Asset.Assets.Icons.sent.image, isLoading: store.isTransferring, disabled: store.isTransferring || store.derivedAccount == nil) {
                        store.send(.transferTapped)
                    }
                }
            )
        }

        return content
            .zFont(.medium, size: 12, style: Design.Text.primary)
            .zashiSheet(isPresented: $showReceiveSheet) { receiveSheet.applyScreenBackground() }
            .zashiSheet(isPresented: Binding(get: { store.showTransferSheet }, set: { store.send(.setShowTransferSheet($0)) })) { transferSheet.applyScreenBackground() }
            .zashiSheet(isPresented: Binding(get: { store.showFundSheet }, set: { store.send(.setShowFundSheet($0)) })) { fundSheet.applyScreenBackground() }
            .zashiSheet(isPresented: Binding(get: { store.showTongoTransferSheet }, set: { store.send(.setShowTongoTransferSheet($0)) })) { tongoTransferSheet.applyScreenBackground() }
            .zashiSheet(isPresented: Binding(get: { store.showWithdrawSheet }, set: { store.send(.setShowWithdrawSheet($0)) })) { withdrawSheet.applyScreenBackground() }
            .zashiSheet(isPresented: Binding(get: { store.showTongoReceiveSheet }, set: { store.send(.setShowTongoReceiveSheet($0)) })) { tongoReceiveSheet.applyScreenBackground() }
    }
    
    private var placeholder: some View {
        VStack(spacing: 12) {
            Asset.Assets.Illustrations.emptyState.image
                .resizable()
                .frame(width: 164, height: 164)
            
            Text(L10n.TransactionHistory.nothingHere)
                .zFont(.semiBold, size: 18, style: Design.Text.primary)
        }
        .frame(maxWidth: .infinity)
    }
    
    private var accountCard: some View {
        VStack(spacing: 12) {
            HStack {
                Text("Account")
                    .zFont(.semiBold, size: 16, style: Design.Text.primary)
                Spacer()
                networkPicker
            }
            
            infoRow(title: "Path", value: store.derivationPath)
            infoRow(title: "Class hash", value: store.classHash)
            infoRow(title: "Address", value: store.derivedAccount?.addressHex ?? "—", monospaced: true)
            infoRow(title: "Public key", value: store.derivedAccount?.publicKeyHex ?? "—", monospaced: true)
            
            if let tx = store.lastDeployTx {
                    infoRow(title: "Last deploy tx", value: shorten(tx))
            }
            if store.isDeploying {
                infoRow(title: "Status", value: "Deploying…")
            }

            if store.isConfidential {
                Divider()
                infoRow(title: "Tongo address", value: store.tongoAddress, monospaced: true)
                infoRow(title: "Tongo pubkey", value: store.tongoPublicKey, monospaced: true)
                infoRow(title: "Index", value: "\(store.tongoIndex)")
                infoRow(title: "Next index", value: "\(store.tongoNextIndex) → \(shorten(store.tongoNextAddress))")
                if let tx = store.lastTongoTx {
                    infoRow(title: "Last Tongo tx", value: shorten(tx))
                }
            }
            
            ZashiButton(
                store.isDeriving ? "Deriving…" : "Re-derive account",
                type: .primary,
                infinityWidth: true,
                accessoryView: store.isDeriving ? AnyView(ProgressView().scaleEffect(0.8)) : AnyView(EmptyView())
            ) {
                store.send(.deriveTapped)
            }
            .disabled(store.isDeriving || store.mnemonic.isEmpty || store.classHash.isEmpty)
        }
        .padding(16)
        .background {
            RoundedRectangle(cornerRadius: Design.Radius._2xl)
                .fill(Design.Surfaces.bgSecondary.color(colorScheme))
        }
    }
    
    private var networkPicker: some View {
        Picker(
            "Network",
            selection: Binding(
                get: { store.network },
                set: { store.send(.setNetwork($0)) }
            )
        ) {
            ForEach(StarknetDemo.State.Network.allCases, id: \.self) { net in
                Text(net.rawValue.capitalized).tag(net)
            }
        }
        .pickerStyle(.segmented)
        .frame(width: 180)
    }
    
    private func infoRow(title: String, value: String, monospaced: Bool = false) -> some View {
        HStack {
            Text(title)
                .zFont(.medium, size: 14, style: Design.Text.secondary)
            Spacer()
            Text(shorten(value))
                .zFont(.medium, addressFont: monospaced, size: 14, style: Design.Text.primary)
                .multilineTextAlignment(.trailing)
        }
    }
    
    private func errorCard(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Error")
                .zFont(.semiBold, size: 16, style: Design.Text.primary)
            Text(message)
                .zFont(.medium, size: 14, style: Design.Text.secondary)
            ZashiButton(
                L10n.General.ok,
                type: .tertiary,
                infinityWidth: false
            ) {
                store.send(.clearError)
            }
        }
        .padding(16)
        .background {
            RoundedRectangle(cornerRadius: Design.Radius._2xl)
                .fill(Design.Surfaces.bgSecondary.color(colorScheme))
        }
    }
    
    // MARK: - Helpers
    private struct CapsuleIconButton: View {
        let image: Image
        let action: () -> Void
        
        var body: some View {
            Button(action: action) {
                image
                    .resizable()
                    .renderingMode(.template)
                    .foregroundStyle(Design.Text.primary.color(.light))
                    .frame(width: 18, height: 18)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background {
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(Design.Surfaces.bgPrimary.color(.light))
                            .shadow(color: .black.opacity(0.06), radius: 8, x: 0, y: 4)
                    }
            }
        }
    }
    
    private func homeButton(_ title: String, icon: Image, isLoading: Bool = false, disabled: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                icon
                    .resizable()
                    .renderingMode(.template)
                    .frame(width: 24, height: 24)
                
                if isLoading {
                    ProgressView()
                        .scaleEffect(0.8)
                } else {
                    Text(title)
                }
            }
            .frame(minWidth: 76, maxWidth: 84, minHeight: 76, maxHeight: 84, alignment: .center)
            .aspectRatio(1, contentMode: .fit)
            .background {
                RoundedRectangle(cornerRadius: Design.Radius._3xl)
                    .fill(Design.Surfaces.bgPrimary.color(colorScheme))
                    .background {
                        RoundedRectangle(cornerRadius: Design.Radius._3xl)
                            .stroke(Design.Utility.Gray._100.color(colorScheme))
                    }
            }
            .shadow(color: .black.opacity(0.02), radius: 0.66667, x: 0, y: 1.33333)
            .shadow(color: .black.opacity(0.08), radius: 1.33333, x: 0, y: 1.33333)
            .padding(.bottom, 4)
        }
        .disabled(disabled || isLoading)
    }
    
    private func shorten(_ hex: String, prefix: Int = 6, suffix: Int = 4) -> String {
        guard hex.count > (prefix + suffix) else { return hex }
        let start = hex.prefix(prefix)
        let end = hex.suffix(suffix)
        return "\(start)…\(end)"
    }
    
    private func displayBalance() -> String {
        let trimmedHex = store.balanceHex.lowercased()
        if trimmedHex == "—" || trimmedHex.isEmpty {
            return "—"
        }
        let normalized = padHex(trimmedHex)
        guard let big = BigUInt(normalized, radix: 16),
              let decimal = Decimal(string: big.description) else {
            return "0.000"
        }
        // STRK uses 18 decimals
        let decimals: Int = 18
        let divisor = powDecimal(Decimal(10), decimals)
        let value = decimal / divisor
        let formatter = NumberFormatter()
        formatter.minimumFractionDigits = 3
        formatter.maximumFractionDigits = 3
        formatter.numberStyle = .decimal
        return formatter.string(from: value as NSNumber) ?? "0.000"
    }
    
    private func ethBalanceDisplay() -> String? {
        let trimmedHex = store.ethBalanceHex.lowercased()
        if trimmedHex == "—" || trimmedHex.isEmpty {
            return nil
        }
        let normalized = padHex(trimmedHex)
        guard let big = BigUInt(normalized, radix: 16),
              let decimal = Decimal(string: big.description) else {
            return nil
        }
        let decimals: Int = 18
        let divisor = powDecimal(Decimal(10), decimals)
        let value = decimal / divisor
        let formatter = NumberFormatter()
        formatter.minimumFractionDigits = 3
        formatter.maximumFractionDigits = 3
        formatter.numberStyle = .decimal
        return formatter.string(from: value as NSNumber)
    }
    
    private func padHex(_ hex: String) -> String {
        let trimmed = hex.replacingOccurrences(of: "0x", with: "")
        let padded = String(repeating: "0", count: max(0, 64 - trimmed.count)) + trimmed
        return padded
    }
    
    private func powDecimal(_ base: Decimal, _ exp: Int) -> Decimal {
        var result = Decimal(1)
        for _ in 0..<exp {
            result *= base
        }
        return result
    }
    
    private func copyAddress() {
        guard let address = store.derivedAccount?.addressHex else { return }
#if canImport(UIKit)
        UIPasteboard.general.string = address
#endif
    }

    private func copyToClipboard(_ value: String) {
#if canImport(UIKit)
        UIPasteboard.general.string = value
#endif
    }

    private var transferSheet: some View {
        VStack(spacing: 16) {
            Capsule()
                .fill(Design.Utility.Gray._200.color(colorScheme))
                .frame(width: 48, height: 5)
                .padding(.top, 8)
            
            Text("Send STRK")
                .zFont(.semiBold, size: 20, style: Design.Text.primary)
            
            VStack(alignment: .leading, spacing: 12) {
                Text("Recipient")
                    .zFont(.semiBold, size: 14, style: Design.Text.secondary)
                TextField(
                    "0x…",
                    text: Binding(
                        get: { store.transferTo },
                        set: { store.send(.setTransferTo($0)) }
                    )
                )
                    .autocapitalization(.none)
                    .disableAutocorrection(true)
                    .padding(12)
                    .background {
                        RoundedRectangle(cornerRadius: Design.Radius._xl)
                            .fill(Design.Surfaces.bgSecondary.color(colorScheme))
                    }
                
                Text("Amount (STRK)")
                    .zFont(.semiBold, size: 14, style: Design.Text.secondary)
                TextField(
                    "0.0",
                    text: Binding(
                        get: { store.transferAmount },
                        set: { store.send(.setTransferAmount($0)) }
                    )
                )
                    .keyboardType(.decimalPad)
                    .padding(12)
                    .background {
                        RoundedRectangle(cornerRadius: Design.Radius._xl)
                            .fill(Design.Surfaces.bgSecondary.color(colorScheme))
                    }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            
            if let tx = store.lastTransferTx {
                infoRow(title: "Last transfer tx", value: shorten(tx))
            }
            if store.isTransferring {
                infoRow(title: "Status", value: "Submitting…")
            }
            
            ZashiButton(
                store.isTransferring ? "Sending…" : "Send",
                type: .primary,
                infinityWidth: true,
                accessoryView: store.isTransferring ? AnyView(ProgressView().scaleEffect(0.8)) : AnyView(EmptyView())
            ) {
                store.send(.transferSubmitted)
            }
            .disabled(store.isTransferring || store.transferTo.isEmpty || store.transferAmount.isEmpty)
            
            Spacer(minLength: 8)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 24)
    }
    
    private var receiveSheet: some View {
        VStack(spacing: 16) {
            Capsule()
                .fill(Design.Utility.Gray._200.color(colorScheme))
                .frame(width: 48, height: 5)
                .padding(.top, 8)
            
            Text("Receive Starknet")
                .zFont(.semiBold, size: 20, style: Design.Text.primary)
            
            VStack(alignment: .leading, spacing: 12) {
                Text("Account address")
                    .zFont(.semiBold, size: 14, style: Design.Text.secondary)
                Text(store.derivedAccount?.addressHex ?? "—")
                    .zFont(.medium, addressFont: true, size: 14, style: Design.Text.primary)
                    .multilineTextAlignment(.leading)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background {
                        RoundedRectangle(cornerRadius: Design.Radius._xl)
                            .fill(Design.Surfaces.bgSecondary.color(colorScheme))
                    }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            
            ZashiButton(L10n.Receive.copy, type: .primary) {
                copyAddress()
                showReceiveSheet = false
            }
            
            Spacer(minLength: 8)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 24)
    }

    private var fundSheet: some View {
        VStack(spacing: 16) {
            Capsule()
                .fill(Design.Utility.Gray._200.color(colorScheme))
                .frame(width: 48, height: 5)
                .padding(.top, 8)

            Text("Fund STRK to Tongo")
                .zFont(.semiBold, size: 20, style: Design.Text.primary)

            VStack(alignment: .leading, spacing: 12) {
                Text("Amount (integer STRK)")
                    .zFont(.semiBold, size: 14, style: Design.Text.secondary)
                TextField(
                    "1",
                    text: Binding(
                        get: { store.fundAmount },
                        set: { store.send(.setFundAmount($0)) }
                    )
                )
                .keyboardType(.numberPad)
                .padding(12)
                .background {
                    RoundedRectangle(cornerRadius: Design.Radius._xl)
                        .fill(Design.Surfaces.bgSecondary.color(colorScheme))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if let tx = store.lastTongoTx {
                infoRow(title: "Last fund tx", value: shorten(tx))
            }
            if store.isTongoLoading {
                infoRow(title: "Status", value: "Submitting…")
            }

            ZashiButton(
                store.isTongoLoading ? "Funding…" : "Fund",
                type: .primary,
                infinityWidth: true,
                accessoryView: store.isTongoLoading ? AnyView(ProgressView().scaleEffect(0.8)) : AnyView(EmptyView())
            ) {
                if let amt = BigInt(store.fundAmount.trimmingCharacters(in: .whitespacesAndNewlines)) {
                    store.send(.tongoFund(amount: amt))
                }
            }
            .disabled(store.isTongoLoading || store.fundAmount.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

            Spacer(minLength: 8)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 24)
    }

    private var tongoTransferSheet: some View {
        VStack(spacing: 16) {
            Capsule()
                .fill(Design.Utility.Gray._200.color(colorScheme))
                .frame(width: 48, height: 5)
                .padding(.top, 8)

            Text("Confidential transfer")
                .zFont(.semiBold, size: 20, style: Design.Text.primary)

            VStack(alignment: .leading, spacing: 12) {
                Text("Send from")
                    .zFont(.semiBold, size: 14, style: Design.Text.secondary)
                let selection = Binding(
                    get: { store.tongoSendIndex ?? store.tongoIndex },
                    set: { store.send(.setTongoSendIndex($0)) }
                )
                Picker("Sender", selection: selection) {
                    ForEach(store.tongoDerived.sorted(by: { $0.index < $1.index }), id: \.index) { acc in
                        Text("Index \(acc.index) · bal \(acc.balance.description)").tag(acc.index)
                    }
                }
                .pickerStyle(.segmented)
            }

            VStack(alignment: .leading, spacing: 12) {
                Text("Recipient pubkey (0x04...)")
                    .zFont(.semiBold, size: 14, style: Design.Text.secondary)
                TextField(
                    "0x04...",
                    text: Binding(
                        get: { store.tongoTransferTo },
                        set: { store.send(.setTongoTransferTo($0)) }
                    )
                )
                .autocapitalization(.none)
                .disableAutocorrection(true)
                .padding(12)
                .background {
                    RoundedRectangle(cornerRadius: Design.Radius._xl)
                        .fill(Design.Surfaces.bgSecondary.color(colorScheme))
                }

                Text("Amount (STRK)")
                    .zFont(.semiBold, size: 14, style: Design.Text.secondary)
                TextField(
                    "1",
                    text: Binding(
                        get: { store.tongoTransferAmount },
                        set: { store.send(.setTongoTransferAmount($0)) }
                    )
                )
                .keyboardType(.numberPad)
                .padding(12)
                .background {
                    RoundedRectangle(cornerRadius: Design.Radius._xl)
                        .fill(Design.Surfaces.bgSecondary.color(colorScheme))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if let tx = store.lastTongoTx {
                infoRow(title: "Last transfer tx", value: shorten(tx))
            }
            if store.isTongoLoading {
                infoRow(title: "Status", value: "Submitting…")
            }

            ZashiButton(
                store.isTongoLoading ? "Sending…" : "Send",
                type: .primary,
                infinityWidth: true,
                accessoryView: store.isTongoLoading ? AnyView(ProgressView().scaleEffect(0.8)) : AnyView(EmptyView())
            ) {
                let amtStr = store.tongoTransferAmount.trimmingCharacters(in: .whitespacesAndNewlines)
                if let amt = BigInt(amtStr) {
                    store.send(.tongoTransfer(to: store.tongoTransferTo, amount: amt))
                }
            }
            .disabled(store.isTongoLoading || store.tongoTransferTo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || store.tongoTransferAmount.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

            Spacer(minLength: 8)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 24)
    }

    private var withdrawSheet: some View {
        VStack(spacing: 16) {
            Capsule()
                .fill(Design.Utility.Gray._200.color(colorScheme))
                .frame(width: 48, height: 5)
                .padding(.top, 8)

            Text("Withdraw to L1")
                .zFont(.semiBold, size: 20, style: Design.Text.primary)

            VStack(alignment: .leading, spacing: 12) {
                Text("L1 address (0x...)")
                    .zFont(.semiBold, size: 14, style: Design.Text.secondary)
                TextField(
                    "0x...",
                    text: Binding(
                        get: { store.tongoWithdrawTo },
                        set: { store.send(.setWithdrawTo($0)) }
                    )
                )
                .autocapitalization(.none)
                .disableAutocorrection(true)
                .padding(12)
                .background {
                    RoundedRectangle(cornerRadius: Design.Radius._xl)
                        .fill(Design.Surfaces.bgSecondary.color(colorScheme))
                }

                Text("Amount (STRK)")
                    .zFont(.semiBold, size: 14, style: Design.Text.secondary)
                TextField(
                    "1",
                    text: Binding(
                        get: { store.tongoWithdrawAmount },
                        set: { store.send(.setWithdrawAmount($0)) }
                    )
                )
                .keyboardType(.numberPad)
                .padding(12)
                .background {
                    RoundedRectangle(cornerRadius: Design.Radius._xl)
                        .fill(Design.Surfaces.bgSecondary.color(colorScheme))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if let tx = store.lastTongoTx {
                infoRow(title: "Last withdraw tx", value: shorten(tx))
            }
            if store.isTongoLoading {
                infoRow(title: "Status", value: "Submitting…")
            }

            ZashiButton(
                store.isTongoLoading ? "Withdrawing…" : "Withdraw",
                type: .primary,
                infinityWidth: true,
                accessoryView: store.isTongoLoading ? AnyView(ProgressView().scaleEffect(0.8)) : AnyView(EmptyView())
            ) {
                let amtStr = store.tongoWithdrawAmount.trimmingCharacters(in: .whitespacesAndNewlines)
                if let amt = BigInt(amtStr) {
                    store.send(.tongoWithdraw(to: store.tongoWithdrawTo, amount: amt))
                }
            }
            .disabled(store.isTongoLoading || store.tongoWithdrawTo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || store.tongoWithdrawAmount.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

            Spacer(minLength: 8)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 24)
    }

    private var tongoReceiveSheet: some View {
        VStack(spacing: 16) {
            Capsule()
                .fill(Design.Utility.Gray._200.color(colorScheme))
                .frame(width: 48, height: 5)
                .padding(.top, 8)

            Text("Receive (Tongo)")
                .zFont(.semiBold, size: 20, style: Design.Text.primary)

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Derived addresses")
                        .zFont(.semiBold, size: 14, style: Design.Text.secondary)

                    if store.tongoDerived.isEmpty {
                        Text("No derived addresses yet")
                            .zFont(.medium, size: 13, style: Design.Text.secondary)
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background {
                                RoundedRectangle(cornerRadius: Design.Radius._xl)
                                    .fill(Design.Surfaces.bgSecondary.color(colorScheme))
                            }
                    }

                    ForEach(store.tongoDerived.sorted(by: { $0.index < $1.index }), id: \.index) { acc in
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Index \(acc.index)")
                                    .zFont(.medium, size: 12, style: Design.Text.secondary)
                                Text(acc.publicKeyHex)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                    .zFont(.medium, addressFont: true, size: 13, style: Design.Text.primary)
                            }
                            Spacer()
                            Button {
                                copyToClipboard(acc.publicKeyHex)
                            } label: {
                                Image(systemName: "doc.on.doc")
                            }
                        }
                        .padding(12)
                        .background {
                            RoundedRectangle(cornerRadius: Design.Radius._xl)
                                .fill(Design.Surfaces.bgSecondary.color(colorScheme))
                        }
                    }

                    if store.tongoNextAddress != "—" {
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Next index \(store.tongoNextIndex)")
                                    .zFont(.medium, size: 12, style: Design.Text.secondary)
                                Text(store.tongoNextAddress)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                    .zFont(.medium, addressFont: true, size: 13, style: Design.Text.primary)
                            }
                            Spacer()
                            Button {
                                copyToClipboard(store.tongoNextAddress)
                            } label: {
                                Image(systemName: "doc.on.doc")
                            }
                        }
                        .padding(12)
                        .background {
                            RoundedRectangle(cornerRadius: Design.Radius._xl)
                                .fill(Design.Surfaces.bgSecondary.color(colorScheme))
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 8)
            }

            ZashiButton(
                store.isTongoLoading ? "Deriving…" : "Derive next",
                type: .primary,
                infinityWidth: true,
                accessoryView: store.isTongoLoading ? AnyView(ProgressView().scaleEffect(0.8)) : AnyView(EmptyView())
            ) {
                store.send(.tongoDeriveNext)
            }
            .disabled(store.isTongoLoading)

            Spacer(minLength: 12)
        }
        .frame(maxWidth: .infinity, minHeight: 520, alignment: .top)
        .padding(.horizontal, 20)
        .padding(.bottom, 24)
        .onAppear {
            store.send(.tongoDiscover)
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
#else
import SwiftUI
import ComposableArchitecture

public struct StarknetDemoView: View {
    public init(store: StoreOf<StarknetDemo>) { }
    
    public var body: some View {
        Text("Starknet demo is available on iOS.")
    }
}
#endif
