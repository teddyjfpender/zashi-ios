import Foundation
import GhostWalletSDK
@preconcurrency import Starknet

@main
struct StarknetDeployCLI {
    static func main() async {
        // Defaults per user request
        let mnemonic = "fury luggage exchange awkward know mom bamboo hobby yard husband crater program fatigue umbrella faculty gather glide cancel lonely badge problem border fossil hello"
        let derivationPath = "m/44'/9004'/0'/0/0"
        let ozClassHash = "0x05b4b537eaa2399e3aa99c4e2e0208ebd6c71bc1467938cd52c798c601e43564"
        let rpcURL = URL(string: "https://starknet-sepolia.g.alchemy.com/starknet/version/rpc/v0_9/B-Gw-B-hV805x00WY6hXRJc3OMqU-zxQ")!

        do {
            print("🔑 Deriving account…")
            let privKeyHex = try StarknetHD.starkPrivateKeyHex(
                mnemonic: mnemonic,
                passphrase: "",
                path: derivationPath
            )
            let signer = try StarknetHD.signer(
                mnemonic: mnemonic,
                passphrase: "",
                path: derivationPath
            )
            guard let classHashFelt = Felt(fromHex: ozClassHash) else {
                throw NSError(domain: "CLI", code: 1, userInfo: [NSLocalizedDescriptionKey: "Invalid class hash"])
            }
            let derived = AccountDerivation.deriveAccountAddress(
                from: signer,
                config: .init(classHash: classHashFelt, salt: .zero)
            )
            print("📬 Address: \(derived.address.toHex())")
            print("📣 Public key: \(signer.publicKey.toHex())")

            let provider = StarknetProvider(url: rpcURL)

            // If already deployed, show nonce and exit
            if let nonce = try? await provider.send(request: RequestBuilder.getNonce(of: derived.address, at: .tag(.latest))) {
                print("ℹ️ Account already deployed. Nonce: \(nonce)")
                return
            }

            // Fee estimation
            let feeParams = StarknetDeployAccountParamsV3(
                nonce: .zero,
                resourceBounds: .zero
            )
            let estimationTx = try signer.toAccount(address: derived.address, provider: provider).signDeployAccountV3(
                classHash: derived.classHash,
                calldata: derived.constructorCalldata,
                salt: derived.salt,
                params: feeParams,
                forFeeEstimation: true
            )
            let feeEstimates = try await provider.send(
                request: RequestBuilder.estimateFee(
                    for: [estimationTx],
                    at: .tag(.latest),
                    simulationFlags: []
                )
            )
            guard let feeEstimate = feeEstimates.first else {
                throw NSError(domain: "CLI", code: 2, userInfo: [NSLocalizedDescriptionKey: "No fee estimate"])
            }
            let resourceBounds = feeEstimate.toResourceBounds()
            print("💰 Estimated overall fee: \(feeEstimate.overallFee)")

            // Sign real deploy
            let deployTx = try signer.toAccount(address: derived.address, provider: provider).signDeployAccountV3(
                classHash: derived.classHash,
                calldata: derived.constructorCalldata,
                salt: derived.salt,
                resourceBounds: resourceBounds
            )

            let response: StarknetDeployAccountResponse = try await provider.send(
                request: RequestBuilder.addDeployAccountTransaction(deployTx)
            )
            print("🚀 Deploy tx hash: \(response.transactionHash.toHex())")
        } catch {
            fputs("❌ Deploy failed: \(error)\n", stderr)
            exit(1)
        }
    }
}

private extension StarkCurveSigner {
    func toAccount(address: Felt, provider: StarknetProviderProtocol) -> StarknetAccount {
        StarknetAccount(
            address: address,
            signer: self,
            provider: provider,
            chainId: .sepolia,
            cairoVersion: .one
        )
    }
}
