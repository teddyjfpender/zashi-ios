import SwiftUI
import StoreKit
import ComposableArchitecture
import Generated
import Models
import NotEnoughFreeSpace
import Welcome
import ExportLogs
import OnboardingFlow
import ZcashLightClientKit
import UIComponents
import DeeplinkWarning
import OSStatusError

// Path
import CurrencyConversionSetup
import Home
import Receive
import RecoveryPhraseDisplay
import CoordFlows
import ServerSetup
import Settings
import StarknetDemo
import TorSetup

public struct RootView: View {
    @Environment(\.scenePhase) var scenePhase
    @State var covered = false
    @State private var accountSwitchSheetHeight: CGFloat = .zero
    
    @Perception.Bindable var store: StoreOf<Root>
    let tokenName: String
    let networkType: NetworkType

    public init(store: StoreOf<Root>, tokenName: String, networkType: NetworkType) {
        self.store = store
        self.tokenName = tokenName
        self.networkType = networkType
    }
    
    public var body: some View {
        switchOverDestination()
            .overlay {
                if covered {
                    VStack {
                        ZashiIcon()
                            .scaleEffect(2.0)
                            .padding(.bottom, 180)
                    }
                    .applyScreenBackground()
                }
            }
            .onChange(of: scenePhase) { value in
                covered = value == .background
            }
    }
}

// MARK: - Account Switcher Sheet (reused for Starknet)

private struct AccountSwitchSheetView: View {
    @Environment(\.colorScheme) var colorScheme
    @Perception.Bindable var store: StoreOf<Home>
    @Binding var sheetHeight: CGFloat
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(L10n.Keystone.Drawer.title)
                .zFont(.semiBold, size: 20, style: Design.Text.primary)
                .padding(.top, 32)
                .padding(.bottom, 24)
                .padding(.horizontal, 20)
            
            ForEach(store.walletAccounts, id: \.self) { walletAccount in
                walletAccountRow(
                    icon: walletAccount.vendor.icon(),
                    title: walletAccount.vendor.name(),
                    address: walletAccount.unifiedAddress ?? L10n.Receive.Error.cantExtractUnifiedAddress,
                    selected: store.selectedWalletAccount == walletAccount
                ) {
                    store.send(.walletAccountTapped(walletAccount))
                }
            }
            
            if store.featureFlags.starknet, let starknet = store.starknetAccount {
                walletAccountRow(
                    icon: Asset.Assets.Icons.zashiLogoSq.image,
                    title: "Starknet",
                    address: shortHex(starknet.addressHex),
                    selected: false
                ) {
                    store.send(.starknetTapped)
                }
            }
            
            if store.walletAccounts.count == 1 {
                addKeystoneBanner()
                    .padding(.top, 8)
                    .onTapGesture {
                        store.send(.keystoneBannerTapped)
                    }
                
                ZashiButton(
                    L10n.Keystone.connect,
                    type: .secondary
                ) {
                    store.send(.addKeystoneHWWalletTapped)
                }
                .padding(.top, 32)
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            } else {
                Color.clear
                    .frame(height: 1)
                    .padding(.bottom, 23)
            }
        }
        .padding(.horizontal, 4)
        .background {
            GeometryReader { proxy in
                Color.clear
                    .task {
                        sheetHeight = proxy.size.height
                    }
            }
        }
    }
    
    @ViewBuilder
    private func walletAccountRow(
        icon: Image,
        title: String,
        address: String,
        selected: Bool = false,
        action: (() -> Void)? = nil
    ) -> some View {
        Button {
            action?()
        } label: {
            HStack(spacing: 0) {
                icon
                    .resizable()
                    .frame(width: 24, height: 24)
                    .padding(8)
                    .background {
                        Circle()
                            .fill(Design.Surfaces.bgAlt.color(colorScheme))
                    }
                    .padding(.trailing, 12)
                
                VStack(alignment: .leading, spacing: 0) {
                    Text(title)
                        .zFont(.semiBold, size: 16, style: Design.Text.primary)
                    
                    Text(address.zip316)
                        .zFont(addressFont: true, size: 12, style: Design.Text.tertiary)
                }
                
                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background {
                if selected {
                    RoundedRectangle(cornerRadius: Design.Radius._2xl)
                        .fill(Design.Surfaces.bgSecondary.color(colorScheme))
                }
            }
        }
    }
    
    @ViewBuilder
    private func addKeystoneBanner() -> some View {
        HStack(spacing: 0) {
            HStack(alignment: .top, spacing: 0) {
                Asset.Assets.Partners.keystoneLogo.image
                    .resizable()
                    .frame(width: 32, height: 32)
                    .padding(4)
                    .background {
                        Circle()
                            .fill(Design.Surfaces.bgAlt.color(colorScheme))
                    }
                    .padding(.trailing, 12)
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.Keystone.Drawer.Banner.title)
                        .zFont(.semiBold, size: 16, style: Design.Text.primary)
                    Text(L10n.Keystone.Drawer.Banner.desc)
                        .zFont(size: 14, style: Design.Text.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer()
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .background {
            RoundedRectangle(cornerRadius: Design.Radius._2xl)
                .fill(Design.Surfaces.bgSecondary.color(colorScheme))
        }
    }
    
    private func shortHex(_ value: String) -> String {
        let lower = value.lowercased()
        guard lower.count > 12 else { return lower }
        let prefix = lower.prefix(6)
        let suffix = lower.suffix(4)
        return "\(prefix)…\(suffix)"
    }
}

private struct FeatureFlagWrapper: Identifiable, Equatable, Comparable {
    let name: FeatureFlag
    let isEnabled: Bool
    var id: String { name.rawValue }

    static func < (lhs: FeatureFlagWrapper, rhs: FeatureFlagWrapper) -> Bool {
        lhs.name.rawValue < rhs.name.rawValue
    }

    static func == (lhs: FeatureFlagWrapper, rhs: FeatureFlagWrapper) -> Bool {
        lhs.name.rawValue == rhs.name.rawValue
    }
}

private extension RootView {
    private var homeStore: StoreOf<Home> {
        store.scope(state: \.homeState, action: \.home)
    }
    
    @ViewBuilder func switchOverDestination() -> some View {
        WithPerceptionTracking {
            Group {
                switch store.destinationState.destination {
                case .deeplinkWarning:
                    NavigationView {
                        DeeplinkWarningView(
                            store: store.scope(
                                state: \.deeplinkWarningState,
                                action: \.deeplinkWarning
                            )
                        )
                    }
                    .navigationViewStyle(.stack)
                    .overlayedWithSplash(store.splashAppeared) {
                        store.send(.splashRemovalRequested)
                    }
                    
                case .notEnoughFreeSpace:
                    NavigationView {
                        NotEnoughFreeSpaceView(
                            store: store.scope(
                                state: \.notEnoughFreeSpaceState,
                                action: \.notEnoughFreeSpace
                            )
                        )
                    }
                    .navigationViewStyle(.stack)
                    .overlayedWithSplash(store.splashAppeared) {
                        store.send(.splashRemovalRequested)
                    }

                case .osStatusError:
                    NavigationView {
                        OSStatusErrorView(
                            store: store.scope(
                                state: \.osStatusErrorState,
                                action: \.osStatusError
                            )
                        )
                    }
                    .navigationViewStyle(.stack)
                    .overlayedWithSplash(store.splashAppeared) {
                        store.send(.splashRemovalRequested)
                    }

                case .home:
                    homeNavigationView

                case .onboarding:
                    NavigationView {
                        PlainOnboardingView(
                            store: store.scope(
                                state: \.onboardingState,
                                action: \.onboarding
                            )
                        )
                    }
                    .navigationViewStyle(.stack)
                    .overlayedWithSplash(store.splashAppeared) {
                        store.send(.splashRemovalRequested)
                    }

                case .startup:
                    ZStack(alignment: .topTrailing) {
                        debugView(store)
                            .transition(.opacity)
                    }
                    
                case .welcome:
                    WelcomeView(
                        store: store.scope(
                            state: \.welcomeState,
                            action: \.welcome
                        )
                    )
                }
            }
            .onOpenURL(perform: { store.goToDeeplink($0) })
            .alert(
                store:
                    store.scope(
                        state: \.$alert,
                        action: \.alert
                    )
            )
            .alert(store: store.scope(
                state: \.exportLogsState.$alert,
                action: \.exportLogs.alert
            ))
            .fullScreenCover(
                isPresented:
                    Binding(
                        get: { store.serverSetupViewBinding },
                        set: { store.send(.serverSetupBindingUpdated($0)) }
                    )
            ) {
                NavigationView {
                    ServerSetupView(
                        store:
                            store.scope(
                                state: \.serverSetupState,
                                action: \.serverSetup
                            )
                    ) {
                        store.send(.serverSetupBindingUpdated(false))
                    }
                }
            }

            shareLogsView(store)
            shareView()
            
            if let supportData = store.supportData {
                UIMailDialogView(
                    supportData: supportData,
                    completion: {
                        store.send(.shareFinished)
                    }
                )
                // UIMailDialogView only wraps MFMailComposeViewController presentation
                // so frame is set to 0 to not break SwiftUIs layout
                .frame(width: 0, height: 0)
            }
        }
        .toast()
    }
}

private extension RootView {
    @ViewBuilder func shareLogsView(_ store: StoreOf<Root>) -> some View {
        if store.exportLogsState.isSharingLogs {
            UIShareDialogView(
                activityItems: store.exportLogsState.zippedLogsURLs
            ) {
                store.send(.exportLogs(.shareFinished))
            }
            // UIShareDialogView only wraps UIActivityViewController presentation
            // so frame is set to 0 to not break SwiftUIs layout
            .frame(width: 0, height: 0)
        } else {
            EmptyView()
        }
    }
    
    @ViewBuilder func shareView() -> some View {
        if let message = store.messageShareBinding {
            UIShareDialogView(activityItems: [
                ShareableMessage(
                    title: L10n.SendFeedback.Share.title,
                    message: message,
                    desc: L10n.SendFeedback.Share.desc
                ),
            ]) {
                store.send(.shareFinished)
            }
            // UIShareDialogView only wraps UIActivityViewController presentation
            // so frame is set to 0 to not break SwiftUIs layout
            .frame(width: 0, height: 0)
        } else {
            EmptyView()
        }
    }

    @ViewBuilder func debugView(_ store: StoreOf<Root>) -> some View {
        VStack(alignment: .leading) {
            if store.destinationState.previousDestination == .home {
                ZashiButton(L10n.General.back) {
                    store.goToDestination(.home)
                }
                .frame(width: 150)
                .padding()
            }

            List {
                Section(header: Text(L10n.Root.Debug.title)) {
                    Button(L10n.Root.Debug.Option.exportLogs) {
                        store.send(.exportLogs(.start))
                    }
                    .disabled(store.exportLogsState.exportLogsDisabled)

#if DEBUG
                    Button(L10n.Root.Debug.Option.appReview) {
                        store.send(.debug(.rateTheApp))
                        if let currentScene = UIApplication.shared.connectedScenes.first as? UIWindowScene {
                            SKStoreReviewController.requestReview(in: currentScene)
                        }
                    }
#endif
                    
                    Button(L10n.Root.Debug.Option.copySeed) {
                        store.send(.debug(.copySeedToPasteboard))
                    }

                    Button(L10n.Root.Debug.Option.rescanBlockchain) {
                        store.send(.debug(.rescanBlockchain))
                    }

                    Button(L10n.Root.Debug.Option.nukeWallet) {
                        store.send(.initialization(.resetZashiRequest(true)))
                    }

                    if store.featureFlags.starknet {
                        Button("Starknet Demo") {
                            store.path = .starknetDemo
                        }
                    }
                }
            }
            .confirmationDialog(
                store: store.scope(
                    state: \.$confirmationDialog,
                    action: \.confirmationDialog
                )
            )
        }
        .navigationBarTitle(L10n.Root.Debug.navigationTitle)
    }
    
    @ViewBuilder
    private var homeNavigationView: some View {
        NavigationView {
            HomeView(
                store: homeStore,
                tokenName: tokenName
            )
            .navigationLinkEmpty(isActive: store.bindingFor(.settings)) {
                SettingsView(
                    store:
                        store.scope(
                            state: \.settingsState,
                            action: \.settings)
                )
            }
            .navigationLinkEmpty(isActive: store.bindingFor(.receive)) {
                ReceiveView(
                    store:
                        store.scope(
                            state: \.receiveState,
                            action: \.receive),
                    networkType: networkType,
                    tokenName: tokenName
                )
            }
            .navigationLinkEmpty(isActive: store.bindingFor(.requestZecCoordFlow)) {
                RequestZecCoordFlowView(
                    store:
                        store.scope(
                            state: \.requestZecCoordFlowState,
                            action: \.requestZecCoordFlow),
                    tokenName: tokenName
                )
            }
            .navigationLinkEmpty(isActive: store.bindingFor(.sendCoordFlow)) {
                SendCoordFlowView(
                    store:
                        store.scope(
                            state: \.sendCoordFlowState,
                            action: \.sendCoordFlow),
                    tokenName: tokenName
                )
            }
            .navigationLinkEmpty(isActive: store.bindingFor(.scanCoordFlow)) {
                ScanCoordFlowView(
                    store:
                        store.scope(
                            state: \.scanCoordFlowState,
                            action: \.scanCoordFlow),
                    tokenName: tokenName
                )
            }
            .navigationLinkEmpty(isActive: store.bindingFor(.addKeystoneHWWalletCoordFlow)) {
                AddKeystoneHWWalletCoordFlowView(
                    store:
                        store.scope(
                            state: \.addKeystoneHWWalletCoordFlowState,
                            action: \.addKeystoneHWWalletCoordFlow),
                    tokenName: tokenName
                )
            }
            .navigationLinkEmpty(isActive: store.bindingFor(.transactionsCoordFlow)) {
                TransactionsCoordFlowView(
                    store:
                        store.scope(
                            state: \.transactionsCoordFlowState,
                            action: \.transactionsCoordFlow),
                    tokenName: tokenName
                )
            }
            .navigationLinkEmpty(isActive: store.bindingFor(.walletBackup)) {
                WalletBackupCoordFlowView(
                    store:
                        store.scope(
                            state: \.walletBackupCoordFlowState,
                            action: \.walletBackupCoordFlow)
                )
            }
            .navigationLinkEmpty(isActive: store.bindingFor(.currencyConversionSetup)) {
                CurrencyConversionSetupView(
                    store:
                        store.scope(
                            state: \.currencyConversionSetupState,
                            action: \.currencyConversionSetup)
                )
            }
            .navigationLinkEmpty(isActive: store.bindingFor(.torSetup)) {
                TorSetupView(
                    store:
                        store.scope(
                            state: \.torSetupState,
                            action: \.torSetup)
                )
            }
            .navigationLinkEmpty(isActive: store.bindingFor(.swapAndPayCoordFlow)) {
                SwapAndPayCoordFlowView(
                    store:
                        store.scope(
                            state: \.swapAndPayCoordFlowState,
                            action: \.swapAndPayCoordFlow),
                    tokenName: tokenName
                )
            }
            .navigationLinkEmpty(isActive: store.bindingFor(.starknetDemo)) {
                StarknetDemoView(
                    store:
                        store.scope(
                            state: \.starknetDemoState,
                            action: \.starknetDemo
                        )
                )
            }
            .popover(isPresented: $store.signWithKeystoneCoordFlowBinding) {
                SignWithKeystoneCoordFlowView(
                    store:
                        store.scope(
                            state: \.signWithKeystoneCoordFlowState,
                            action: \.signWithKeystoneCoordFlow),
                    tokenName: tokenName
                )
            }
            .zashiSheet(
                isPresented: Binding(
                    get: { store.homeState.accountSwitchRequest },
                    set: { _ in store.send(.home(.accountSwitchTapped)) }
                )
            ) {
                AccountSwitchSheetView(
                    store: homeStore,
                    sheetHeight: $accountSwitchSheetHeight
                )
                .applyScreenBackground()
            }
        }
        .navigationViewStyle(.stack)
        .overlayedWithSplash(store.splashAppeared) {
            store.send(.splashRemovalRequested)
        }
    }
}

// MARK: - Previews

#Preview {
    NavigationView {
        RootView(
            store: StoreOf<Root>(
                initialState: .initial
            ) {
                Root()
            },
            tokenName: "ZEC",
            networkType: .testnet
        )
    }
}

// MARK: - Binding

extension StoreOf<Root> {
    func bindingFor(_ path: Root.State.Path) -> Binding<Bool> {
        Binding<Bool>(
            get: { self.path == path },
            set: { self.path = $0 ? path : nil }
        )
    }
}

// MARK: Placeholders

extension Root.State {
    public static var initial: Self {
        .init(
            debugState: .initial,
            destinationState: .initial,
            exportLogsState: .initial,
            onboardingState: .initial,
            phraseDisplayState: .initial,
            //tabsState: .initial,
            walletConfig: .initial,
            welcomeState: .initial
        )
    }
}

extension Root {
    public static var placeholder: StoreOf<Root> {
        StoreOf<Root>(
            initialState: .initial
        ) {
            Root()
                //.logging()
        }
    }
}
