# Using the `ghost` Starknet wallet code inside Zashi

This note explains how to reuse the `starknet_wallet_demo/ghost` codebase inside Zashi without rewriting its core. It maps Ghost’s packages to Zashi’s architecture, highlights compatibility constraints, and gives step-by-step integration guidance (copy/re-arrange only).

## What’s in `ghost`
- `packages/wallet-sdk` (SwiftPM, tools 6.0, iOS 17/macOS 14): wrapper around `starknet.swift` with key derivation (`KeyDerivation/*`), account/address derivation (`Wallet/AccountDerivation.swift`), network presets (`Wallet/StarknetNetwork.swift`), and a minimal wallet (`Wallet/StarknetWallet.swift`) exposing `strkBalance` and `transferSTRK`. Uses `Tongo` + `SHE` internally.
- `packages/tongo` (tools 5.9, iOS 17/macOS 14): Swift port of the privacy layer (operations, proofs, account state). Depends on `SHE`, `starknet.swift`, `CryptoSwift`, `Base58Swift`. Extensive ops/provers live under `Sources/Tongo`.
- `packages/she` (tools 6.0, iOS 16/macOS 13): ElGamal + ZK proof primitives using `BigInt`, `swift-crypto`, and `starknet.swift`.
- `packages/testing`: Simple devnet utilities/fixtures (`Sources/Testing/Testing.swift`).
- `test-vectors`: JSON vectors (ElGamal, Schnorr, range proofs) validated by `Tongo` tests.
- `apps/ios/WalletApp`: Minimal SwiftUI demo (`AppState.swift`, `ContentView.swift`) showing mnemonic → key derivation → balance fetch via `StarknetWallet`.
- `packages/design-system`: Ghost UI tokens/components (we won’t import; Zashi’s design system stays authoritative).

## Compatibility constraints
- Ghost packages require Swift 6.0+ and minimum iOS 17 (WalletSDK bumps platform to match `tongo`). Zashi’s modules package is Swift 5.7, iOS 16.
- Options:
  - **Hackathon-fast**: Add Ghost packages as local SwiftPM deps and build a Starknet-only feature target that opts into Swift 6/iOS 17. This is the least code change but raises the min iOS for the Starknet build/scheme.
  - **Safer-without-raising-app-min**: Copy the packages under `modules/Vendors/Ghost/*`, retarget manifests to Swift 5.9 and iOS 16 where possible, and only adjust code if the compiler demands it (no functional rewrites). This keeps the main app target at iOS 16 but may require small shims for any Swift 6-only APIs/macros.

## Recommended integration steps (copy/reuse, no rewrites)
1) **Vendor packages locally**
   - Copy `packages/she`, `packages/tongo`, `packages/wallet-sdk`, `packages/testing` into `modules/Vendors/Ghost/…` (keep relative paths so WalletSDK can still see `../tongo` and `../she`).
   - If sticking with Swift 6/iOS 17 for Starknet-only targets, leave manifests as-is. If keeping Zashi at iOS 16, lower manifests to `// swift-tools-version:5.9` and `.iOS(.v16)` (WalletSDK currently sets `.iOS(.v17)`; lowering may need minor fixes but keeps code intact).

2) **Expose Ghost through Zashi-style dependencies**
   - Add new SwiftPM targets in `modules/Package.swift`:
     - `GhostSHE` → path `Vendors/Ghost/she`
     - `GhostTongo` → path `Vendors/Ghost/tongo`
     - `GhostWalletSDK` → path `Vendors/Ghost/wallet-sdk`
     - `GhostTesting` (optional, for devnet checks) → path `Vendors/Ghost/testing`
   - Create a thin TCA dependency wrapper (e.g., `modules/Sources/Dependencies/StarknetWalletClient`) that calls:
     - `StarknetHD.starkPrivateKeyHex` + `AccountDerivation.deriveAccountAddress` for mnemonic → key → contract address (see `Wallet/AccountDerivation.swift`).
     - `StarknetWallet.strkBalance` and `transferSTRK` (see `Wallet/StarknetWallet.swift`).
     - Network presets from `StarknetNetwork` (mainnet/sepolia).
   - If Tongo features are needed (private ops/proofs), surface a separate dependency `TongoClient` that wraps `Operations/*` and provers.

3) **State separation and storage**
   - Keep Starknet mnemonics/keys separate from Zcash keys. Either reuse `WalletStorage` with a namespaced key or add a `StarknetStorage` dependency that persists mnemonics/derived addresses in Keychain.
   - Shared caches: add new `@Shared` keys for Starknet accounts/transactions/feature flag; do not mix with Zcash caches.

4) **Feature wiring (TCA)**
   - Add a `starknet` feature flag (see `modules/Sources/Models/FeatureFlags.swift`) and enable it in the hackathon scheme.
   - New features under `modules/Sources/Features/Starknet/*`:
     - Onboarding/import: use `StarknetHD` + `AccountDerivation` to derive an address; display contract address and class hash info.
     - Home: show STRK balance (from `StarknetWallet.strkBalance`) and activity list. If reusing ZEC UI, map Starknet txs into `TransactionState` or create Starknet-specific list/detail views.
     - Receive: display derived contract address + QR (reuse existing QR component).
     - Send: build calldata for STRK transfer using `transferSTRK`; show fee/resource bounds estimation if added later.
     - (Optional) Private ops: trigger Tongo operations/provers for confidential workflows; serialize via `SerializableOperation` helpers in `Tongo/Operations.swift`.
   - Hook into `Root.Path`/`RootStore` with a guarded `Scope` so Starknet navigation is enabled only when the flag is on. Add an entry point button/card on `HomeView`.

5) **Design system alignment**
   - Ignore Ghost `design-system`; reuse Zashi’s generated `Design` tokens and existing UI components. Only import Ghost assets if strictly needed; otherwise re-skin Starknet screens with the existing design language.

6) **Testing and validation**
   - Run package tests where applicable:
     - `cd modules/Vendors/Ghost/wallet-sdk && swift test`
     - `cd modules/Vendors/Ghost/tongo && swift test -c release --filter TestVectorValidationTests` (uses `test-vectors/comprehensive-test-vectors.json`).
     - `cd modules/Vendors/Ghost/she && swift test`
   - Integration tests against devnet: use `DevnetUtilities` from `packages/testing` (`Sources/Testing/Testing.swift`) and start `starknet-devnet` with seed 0 to match fixtures.
   - Add Zashi reducer tests for the new `Starknet*` features using the TCA test store and mocked `StarknetWalletClient`.

7) **Demo flow (Xcode simulator)**
   - Create a `Zashi-StarknetDemo` scheme that:
     - Sets the Starknet feature flag on.
     - Points RPC to Sepolia or local devnet.
     - Includes Ghost packages in the build (Swift 6/iOS 17 if taking the fast path).
   - Demo script: import/generate mnemonic → derive address (m/44'/9004'/0'/0/0) → show address/QR → fetch STRK balance → send a small STRK transfer → view it in the activity list.

## File references to know
- Key derivation: `starknet_wallet_demo/ghost/packages/wallet-sdk/Sources/WalletSDK/KeyDerivation/MnemonicStarknet.swift`
- Account address calc: `starknet_wallet_demo/ghost/packages/wallet-sdk/Sources/WalletSDK/Wallet/AccountDerivation.swift`
- Network presets: `starknet_wallet_demo/ghost/packages/wallet-sdk/Sources/WalletSDK/Wallet/StarknetNetwork.swift`
- Wallet API: `starknet_wallet_demo/ghost/packages/wallet-sdk/Sources/WalletSDK/Wallet/StarknetWallet.swift`
- Privacy ops/proofs: `starknet_wallet_demo/ghost/packages/tongo/Sources/Tongo`
- Test vectors: `starknet_wallet_demo/ghost/test-vectors/comprehensive-test-vectors.json`

## Next actions to proceed
1) Decide toolchain path: raise Starknet feature targets to Swift 6/iOS 17, or retarget the vendored packages to 5.9/iOS 16.
2) Vendor the Ghost packages under `modules/Vendors/Ghost/` and add them to `modules/Package.swift` products.
3) Implement the `StarknetWalletClient` dependency and scaffold Starknet TCA features (onboarding, home, send/receive).
4) Wire the feature flag + Home entry point and validate in simulator with a Sepolia account or devnet.***
