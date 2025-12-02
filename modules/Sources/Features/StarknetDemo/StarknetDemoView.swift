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

                    if let error = store.error {
                        errorCard(error)
                            .padding(.top, 24)
                            .screenHorizontalPadding()
                    }

                    activitySection
                        .padding(.top, 24)
                        .screenHorizontalPadding()
                }
            }
            .refreshable {
                store.send(.refreshAll)
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
            .applyScreenBackground()
            .navigationBarHidden(true)
            .onChange(of: store.network) { _ in store.send(.balanceTapped) }
            .task {
                store.send(.onAppear)
            }
            .overlay(alignment: .top) {
                successToast
            }
        }
    }

    @ViewBuilder
    private var successToast: some View {
        if let message = store.successMessage {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundColor(.green)
                Text(message)
                    .zFont(.medium, size: 14, style: Design.Text.primary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background {
                Capsule()
                    .fill(Design.Surfaces.bgPrimary.color(colorScheme))
                    .shadow(color: .black.opacity(0.12), radius: 8, x: 0, y: 4)
            }
            .padding(.top, 60)
            .transition(.move(edge: .top).combined(with: .opacity))
            .onTapGesture {
                store.send(.stopPolling)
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
                    Asset.Assets.Icons.strkLogo.image
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 22, height: 22)
                        .clipShape(Circle())
                    Text("starknet")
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

            // Public/Private toggle
            HStack(spacing: 0) {
                Button {
                    if store.isConfidential {
                        store.send(.toggleConfidential)
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "eye")
                            .font(.system(size: 12, weight: .medium))
                        Text("Public")
                            .zFont(.medium, size: 12, style: store.isConfidential ? Design.Text.secondary : Design.Text.primary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background {
                        if !store.isConfidential {
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(Design.Surfaces.bgPrimary.color(colorScheme))
                        }
                    }
                }
                .buttonStyle(.plain)
                .foregroundColor(!store.isConfidential ? Design.Text.primary.color(colorScheme) : Design.Text.secondary.color(colorScheme))

                Button {
                    if !store.isConfidential {
                        store.send(.toggleConfidential)
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "lock.shield")
                            .font(.system(size: 12, weight: .medium))
                        Text("Private")
                            .zFont(.medium, size: 12, style: store.isConfidential ? Design.Text.primary : Design.Text.secondary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background {
                        if store.isConfidential {
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(Design.Surfaces.bgPrimary.color(colorScheme))
                        }
                    }
                }
                .buttonStyle(.plain)
                .foregroundColor(store.isConfidential ? Design.Text.primary.color(colorScheme) : Design.Text.secondary.color(colorScheme))
            }
            .padding(4)
            .background {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Design.Surfaces.bgSecondary.color(colorScheme))
            }
        }
    }
    
    private var header: some View {
        EmptyView()
    }
    
    private var balanceSection: some View {
        VStack(spacing: 4) {
            if store.isConfidential {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(store.tongoDerived.sorted(by: { $0.index < $1.index }), id: \.index) { acc in
                            let isSelected = (store.tongoSelectedIndex ?? store.tongoIndex) == acc.index
                            Button {
                                store.send(.setTongoSelectedIndex(acc.index))
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack(spacing: 4) {
                                        Text("Acct \(acc.index)")
                                            .zFont(.medium, size: 12, style: Design.Text.secondary)
                                        if acc.pending > 0 {
                                            Image(systemName: "arrow.triangle.2.circlepath.circle.fill")
                                                .font(.system(size: 10))
                                                .foregroundColor(.orange)
                                        } else if isSelected {
                                            Image(systemName: "checkmark.circle.fill")
                                                .font(.system(size: 10))
                                                .foregroundColor(.green)
                                        }
                                    }
                                    Text(formatTongoBalance(acc.balance))
                                        .zFont(.semiBold, size: 14, style: Design.Text.primary)
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 12)
                                .background {
                                    RoundedRectangle(cornerRadius: 16)
                                        .fill(isSelected ? Design.Surfaces.bgSecondary.color(colorScheme) : Design.Surfaces.bgPrimary.color(colorScheme))
                                        .shadow(color: .black.opacity(isSelected ? 0.08 : 0.04), radius: 4, x: 0, y: 2)
                                }
                                .overlay {
                                    RoundedRectangle(cornerRadius: 16)
                                        .stroke(isSelected ? Design.Text.primary.color(colorScheme).opacity(0.15) : Color.clear, lineWidth: 1)
                                }
                            }
                            .buttonStyle(.plain)
                        }

                        // Add new account button
                        Button {
                            store.send(.tongoDeriveNext)
                        } label: {
                            VStack(spacing: 4) {
                                Image(systemName: "plus.circle.fill")
                                    .font(.system(size: 18))
                                    .foregroundColor(Design.Text.secondary.color(colorScheme))
                                Text("New")
                                    .zFont(.medium, size: 11, style: Design.Text.secondary)
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background {
                                RoundedRectangle(cornerRadius: 16)
                                    .fill(Design.Surfaces.bgPrimary.color(colorScheme))
                                    .shadow(color: .black.opacity(0.04), radius: 4, x: 0, y: 2)
                            }
                            .overlay {
                                RoundedRectangle(cornerRadius: 16)
                                    .strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [5, 3]))
                                    .foregroundColor(Design.Text.secondary.color(colorScheme).opacity(0.3))
                            }
                        }
                        .buttonStyle(.plain)
                        .disabled(store.isTongoLoading && !store.isPolling)
                        .opacity(store.isTongoLoading && !store.isPolling ? 0.5 : 1)
                    }
                    .padding(.horizontal, 4)
                    .padding(.vertical, 6)
                }
                .padding(.bottom, 8)
            }

            Text(displayBalance())
                .zFont(.semiBold, size: 44, style: Design.Text.primary)
                .contentTransition(.numericText())
                .animation(Animation.easeInOut(duration: 0.3), value: store.balanceHex)
                .redacted(reason: store.isLoading && !store.isPolling ? .placeholder : [])

            Text(store.network == .mainnet ? "STRK · Mainnet" : "STRK · Sepolia")
                .zFont(.medium, size: 14, style: Design.Text.secondary)

            if let eth = ethBalanceDisplay() {
                Text("ETH: \(eth)")
                    .zFont(.medium, size: 12, style: Design.Text.secondary)
                    .contentTransition(.numericText())
                    .animation(Animation.easeInOut(duration: 0.3), value: store.ethBalanceHex)
            }

            if store.isConfidential {
                VStack(spacing: 4) {
                    HStack(spacing: 4) {
                        Image(systemName: "lock.shield.fill")
                            .font(.system(size: 12))
                            .foregroundColor(Design.Text.secondary.color(colorScheme))
                        Text("Confidential balance:")
                            .zFont(.medium, size: 12, style: Design.Text.secondary)
                        Text(formatTongoBalance(store.tongoBalance))
                            .zFont(.semiBold, size: 12, style: Design.Text.primary)
                            .contentTransition(.numericText())
                            .animation(Animation.easeInOut(duration: 0.3), value: store.tongoBalance)
                    }
                    if store.tongoPending > 0 {
                        Text("Pending: \(formatTongoBalance(store.tongoPending))")
                            .zFont(.medium, size: 11, style: Design.Text.secondary)
                            .foregroundColor(.orange)
                    }
                    if store.isTongoLoading && !store.isPolling {
                        ProgressView().scaleEffect(0.7)
                    }
                }
                .padding(.top, 4)
            }
        }
    }

    private func formatTongoBalance(_ balance: BigInt) -> String {
        // Tongo balances are stored in whole units (not wei)
        return "\(balance)"
    }

    // MARK: - Activity Section
    private var activitySection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Activity")
                .zFont(.semiBold, size: 18, style: Design.Text.primary)

            if store.activities.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.system(size: 28))
                        .foregroundColor(Design.Text.secondary.color(colorScheme))
                    Text("No recent activity")
                        .zFont(.medium, size: 14, style: Design.Text.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
            } else {
                VStack(spacing: 0) {
                    ForEach(store.activities.prefix(10)) { activity in
                        activityRow(activity)
                        if activity.id != store.activities.prefix(10).last?.id {
                            Divider()
                                .padding(.leading, 52)
                        }
                    }
                }
                .background {
                    RoundedRectangle(cornerRadius: 16)
                        .fill(Design.Surfaces.bgPrimary.color(colorScheme))
                }
            }
        }
    }

    private func activityRow(_ activity: StarknetActivity) -> some View {
        HStack(spacing: 12) {
            // Icon
            ZStack {
                Circle()
                    .fill(Design.Surfaces.bgSecondary.color(colorScheme))
                    .frame(width: 40, height: 40)
                Image(systemName: activityIcon(for: activity.type))
                    .font(.system(size: 16))
                    .foregroundColor(activityColor(for: activity.type))
            }

            // Title and timestamp
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(activity.type.rawValue)
                        .zFont(.medium, size: 14, style: Design.Text.primary)
                    if activity.isConfidential {
                        Image(systemName: "lock.shield.fill")
                            .font(.system(size: 10))
                            .foregroundColor(Design.Text.secondary.color(colorScheme))
                    }
                }
                Text(timeAgo(from: activity.timestamp))
                    .zFont(.regular, size: 12, style: Design.Text.secondary)
            }

            Spacer()

            // Amount
            if let amount = activity.amount {
                Text(amount)
                    .zFont(.medium, size: 14, style: Design.Text.primary)
                    .foregroundColor(activity.type == .receive || activity.type == .fund ? .green : Design.Text.primary.color(colorScheme))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private func activityIcon(for type: StarknetActivity.ActivityType) -> String {
        switch type {
        case .deploy: return "checkmark.seal.fill"
        case .send: return "arrow.up.right"
        case .receive: return "arrow.down.left"
        case .fund: return "plus.circle.fill"
        case .withdraw: return "arrow.down.to.line"
        case .transfer: return "arrow.left.arrow.right"
        case .rollover: return "arrow.triangle.2.circlepath"
        }
    }

    private func activityColor(for type: StarknetActivity.ActivityType) -> Color {
        switch type {
        case .deploy: return .blue
        case .send: return .orange
        case .receive, .fund: return .green
        case .withdraw: return .purple
        case .transfer: return .cyan
        case .rollover: return .orange
        }
    }

    private func timeAgo(from date: Date) -> String {
        let seconds = Int(-date.timeIntervalSinceNow)
        if seconds < 60 { return "Just now" }
        let minutes = seconds / 60
        if minutes < 60 { return "\(minutes)m ago" }
        let hours = minutes / 60
        if hours < 24 { return "\(hours)h ago" }
        let days = hours / 24
        return "\(days)d ago"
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
    
    
    private func infoRow(title: String, value: String, monospaced: Bool = false, shortened: Bool = true) -> some View {
        HStack {
            Text(title)
                .zFont(.medium, size: 14, style: Design.Text.secondary)
            Spacer()
            Text(shortened ? shorten(value) : value)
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
                infoRow(title: "Status", value: "Submitting…", shortened: false)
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
                infoRow(title: "Status", value: "Submitting…", shortened: false)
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
                infoRow(title: "Status", value: "Submitting…", shortened: false)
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

            Text("Withdraw to L2")
                .zFont(.semiBold, size: 20, style: Design.Text.primary)

            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("L2 address (0x...)")
                        .zFont(.semiBold, size: 14, style: Design.Text.secondary)
                    Spacer()
                    Button {
                        if let address = store.derivedAccount?.addressHex {
                            store.send(.setWithdrawTo(address))
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: store.tongoWithdrawTo == store.derivedAccount?.addressHex ? "checkmark.circle.fill" : "circle")
                                .foregroundColor(store.tongoWithdrawTo == store.derivedAccount?.addressHex ? .green : Design.Text.secondary.color(colorScheme))
                            Text("Use my address")
                                .zFont(.medium, size: 12, style: Design.Text.secondary)
                        }
                    }
                    .buttonStyle(.plain)
                }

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
                infoRow(title: "Status", value: "Submitting…", shortened: false)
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
