# Starknet integration plan for Zashi iOS

This document outlines how to add Starknet while keeping the Zcash implementation intact. It follows the existing TCA + SwiftPM architecture (see `CODE_STRUCTURE.md` and `modules/Package.swift`) and the generated design system (`modules/Sources/Generated/DesignSystem.swift`), and focuses on isolating Starknet core code and UI while reusing existing components.

## Goals and guardrails
- Keep all Zcash features, persistence, and UX unchanged; Starknet is additive and feature-flagged.
- Isolate Starknet networking/crypto/storage into dedicated dependencies so the Zcash SDK surface is untouched.
- Reuse the current design system, typography, spacing, and button styles; only add new assets via SwiftGen.
- Provide a simulator-friendly demo path with bounded network calls and stub data for offline demos.

## Current architecture snapshot
- Entry point: `secant/SecantApp.swift` wires a `RootView` backed by `Root.State/Action` (`modules/Sources/Features/Root`).
- Feature composition: each screen/flow is a TCA feature module (see `modules/Sources/Features`) scoped from `Root`.
- Dependencies: wrappers under `modules/Sources/Dependencies` use `@DependencyClient` for live/mock/test implementations (e.g., `SDKSynchronizer`, `WalletStorage`).
- Shared app state: `@Shared` is used for cross-feature caches (transactions, feature flags, wallet status).
- Design system: generated colors/typography live in `modules/Sources/Generated/DesignSystem.swift`; UI components are under `modules/Sources/UIComponents`.

## Isolation strategy for Starknet
1) **New SwiftPM targets** (no edits to Zcash modules):
   - `StarknetClient` (dependency): thin wrapper over the chosen Starknet SDK/RPC (e.g., `starknet.swift`). Expose account creation, balance, tx history, fee estimation, send, and contract calls. Mirror the `SDKSynchronizer` pattern: `StarknetClientInterface.swift`, `StarknetClientLive.swift`, `StarknetClientTest.swift`.
   - `StarknetStorage` (dependency): Keychain + disk storage for Starknet keys/seeds and cached metadata. Namespaced keys to avoid clashing with `WalletStorage`.
   - `StarknetModels` (models): `StarknetAccount`, `StarknetTransaction`, `StarknetToken`, `StarknetNetwork`, plus light mappers to reuse existing UI where possible.
   - `StarknetSync` (dependency): optional background poller/event stream if the SDK does not push updates; modeled after `SDKSynchronizer` with Combine publishers.

2) **UI/feature modules** (feature-flagged):
   - `StarknetHome`: balance header, recent activity, receive/send entry points, reuse `WalletBalancesView` styling and badges.
   - `StarknetReceive`: address display + QR using existing `Receive` layout and `UIComponents/QR`.
   - `StarknetSendForm` and `StarknetSendConfirmation`: reuse `SendForm`/`SendConfirmation` layout and validators; wire to `StarknetClient` for fee/nonce/submit.
   - `StarknetTransactionList` & `StarknetTransactionDetails`: reuse the list/detail UI by mapping `StarknetTransaction` into the shape expected by `TransactionListView`/`TransactionDetailsView` where feasible; otherwise fork with minimally changed copies under a Starknet namespace.

3) **Feature flag + routing**:
   - Extend `FeatureFlags` (`modules/Sources/Models/FeatureFlags.swift`) with `starknet` and gate all Starknet UI behind it.
   - Add a `path` case in `Root.State.Path` for Starknet flows and a corresponding `Scope` in `Root.core` only when `featureFlags.starknet == true`.
   - Keep Zcash navigation untouched; Starknet lives under its own coordinator (e.g., `StarknetCoordFlow`) paralleling existing flows in `modules/Sources/Features/CoordFlows`.

4) **Shared state separation**:
   - Add new `@Shared` keys for Starknet data (`.starknetAccounts`, `.starknetTransactions`, `.starknetFeatureFlags` if needed). Do not reuse the Zcash caches to avoid mixing histories.
   - Persist Starknet-specific preferences (selected account, last used network) in a new `UserDefaults` namespace or inside `StarknetStorage`.

## Proposed implementation steps
1) **Select a Starknet SDK**  
   - Prefer a Swift-native client (e.g., `starknet.swift`) with async/await; if unavailable, wrap a minimal REST/RPC layer. Add it to `modules/Package.swift` dependencies and pin a version.

2) **Add Starknet dependencies** (`modules/Sources/Dependencies`):
   - `StarknetClientInterface.swift`: define `@DependencyClient` API (`stateStream`, `accounts`, `balance(of:)`, `transactions(account:)`, `estimateFee`, `send(tx:)`, `deployAccount`, `call`, `isSyncing`, etc.).
   - `StarknetClientLive.swift`: adapt the SDK, handle network selection (mainnet/testnet), and surface Combine publishers matching the Root expectations.
   - `StarknetClientTest.swift`: deterministic fixtures for previews/tests/demo toggles.
   - `StarknetStorageInterface.swift` + live/test: key management (mnemonic/private key), nonce cache, preferred RPC URL, feature flag persistence.
   - `StarknetSyncInterface.swift`: optional poller that bridges SDK callbacks into `AnyPublisher<StarknetSyncState, Never>`; stub for tests.

3) **Model layer** (`modules/Sources/Models` or a new `StarknetModels` target):
   - `StarknetAccount`: id, address, public key, network, human label.
   - `StarknetTransaction`: hash, status, direction, timestamp, amount (wei/decimals), fee, nonce, failure reason.
   - `StarknetToken`: symbol/decimals/icon URL for future multi-token support; keep default to STRK/ETH.
   - Provide mappers to `TransactionState` when reusing Zcash list/detail UI; otherwise keep models Starknet-only.

4) **Feature modules** (`modules/Sources/Features/Starknet*`):
   - Scaffold with the TCA template (see `xctemplates/TCA.xctemplate`). Each feature gets its own `State/Action/Environment/Reducer/View`.
   - `StarknetHome`: pulls balances via `StarknetClient`, shows buttons (“Receive”, “Send”, “Activity”, possibly “Bridge/Swap” placeholder). Use `WalletBalancesView` style and `Design` colors; add chain badge so users know they are in Starknet.
   - `StarknetReceive`: QR generation via existing `UIComponents` QR helpers; share/export address with the `Pasteboard` dependency.
   - `StarknetSendForm`: validate address/amount, fetch fee, build transaction; on confirm, route to `StarknetSendConfirmation` that submits via `StarknetClient.send`.
   - `StarknetTransactionList/Details`: paginate via `StarknetClient.transactions`, allow pull-to-refresh, and reuse badges/status colors matching `SwapBadge` semantics.

5) **Root integration** (`modules/Sources/Features/Root/RootStore.swift`):
   - Add `starknetState` and `starknetPath` cases with `Scope(state: \.starknetState, action: \.starknet)`; wrap inside a feature-flag guard so production users are unaffected.
   - Bind entry points: a “Starknet” card/button on `HomeView` (`modules/Sources/Features/Home/HomeView.swift`) that triggers `Root.Action.destination(.starknet)` or pushes the new path.
   - Ensure background tasks stay separated: only the Starknet poller cancels its own effects; leave Zcash `SynchronizerCancelId` untouched.

6) **Design & assets**:
   - Add new icons (Starknet logo, token glyph) to `modules/Sources/Generated/Resources/Assets.xcassets` and regenerate SwiftGen (`modules/swiftgen.yml`).
   - Keep typography through `.zFont` and use `Design.*` colors; avoid introducing new palettes unless added to the design system.
   - Reuse `UIComponents/Buttons`, `UIComponents/Sheets`, and `UIComponents/Toast` for consistency.

7) **Feature flag wiring**:
   - Extend `FeatureFlags` with `starknet` and set it in `secant/SecantApp.swift::setupFeatureFlags()` for the hackathon scheme (testnet only). Default off for shipping schemes.
   - Optionally expose a toggle in `Settings` under a developer/debug section (`RootDebug` or a new “Labs” group) that flips the shared `featureFlags.starknet`.

8) **Testing and previews**:
   - Add reducer tests for Starknet features with `StarknetClientTest` fixtures (send success/failure, fee errors, sync events).
   - Create SwiftUI previews using `.placeholder` stores and mocked balances/transactions.
   - For integration, reuse the existing snapshot style tests used by other features where possible.

9) **Demo plan (Xcode simulators)**:
   - Create a `StarknetDemo` scheme that sets `FEATURE_STARKNET=1` and injects `StarknetClient` with a testnet RPC URL or mocked data.
   - Provide a `StarknetDemoProvider` that issues deterministic fixtures (two accounts, a handful of txs at varied states). Allow switching between “Live testnet” and “Offline demo” via a toggle in `RootDebug`.
   - Demo script: launch simulator → toggle Starknet in Settings/Debug → land on Starknet Home → copy address/scan QR → send a small testnet tx → view it pending/confirmed in the activity list. Keep Zcash flows reachable from the same build to prove nothing regressed.

10) **Rollout and risk containment**:
   - Keep all Starknet code behind the flag until QA completes. No shared models/types should be mutated in-place for Starknet needs.
   - Avoid shared singletons; rely on TCA dependencies and `@Shared` for state propagation to maintain testability.
   - Document RPC endpoints, faucet links, and known limits inside `docs/testing/Starknet.md` (follow-up).

## Files to touch (minimal surface)
- Add modules and SPM entries: `modules/Package.swift` (new targets/dependencies only).
- Root wiring: `modules/Sources/Features/Root/RootStore.swift`, `RootDestination`, `RootCoordinator` for navigation; `HomeView` for the entry point button.
- Feature flag: `modules/Sources/Models/FeatureFlags.swift`, `secant/SecantApp.swift`.
- New Starknet modules under `modules/Sources/Dependencies` and `modules/Sources/Features`.
- Assets + SwiftGen: `modules/Sources/Generated/Resources` -> regenerate `modules/Sources/Generated/DesignSystem.swift`/asset accessors.

Following this plan keeps Starknet strictly additive, reuses the existing design system, and provides a clean demo path without disturbing the current Zcash experience.
