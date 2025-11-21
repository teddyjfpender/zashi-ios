import Foundation
@preconcurrency import Starknet

/// Configuration for account derivation
public struct AccountDerivationConfig {
    /// The class hash of the account contract (e.g., OpenZeppelin account)
    public let classHash: Felt

    /// Salt for address derivation (default: 0)
    public let salt: Felt

    public init(classHash: Felt, salt: Felt = .zero) {
        self.classHash = classHash
        self.salt = salt
    }
}

/// Information about a derived account
public struct DerivedAccountInfo {
    /// The public key used to derive this account
    public let publicKey: Felt

    /// The precalculated contract address
    public let address: Felt

    /// The class hash used
    public let classHash: Felt

    /// The salt used
    public let salt: Felt

    /// Constructor calldata
    public let constructorCalldata: [Felt]

    public init(publicKey: Felt, address: Felt, classHash: Felt, salt: Felt, constructorCalldata: [Felt]) {
        self.publicKey = publicKey
        self.address = address
        self.classHash = classHash
        self.salt = salt
        self.constructorCalldata = constructorCalldata
    }
}

/// Account derivation utilities for Starknet
public enum AccountDerivation {

    /// Calculate the account contract address from a public key.
    ///
    /// This follows the standard OpenZeppelin account pattern where the
    /// constructor takes a single `public_key` parameter.
    ///
    /// - Parameters:
    ///   - publicKey: The Stark public key (Felt)
    ///   - config: Account derivation configuration
    /// - Returns: DerivedAccountInfo with address and metadata
    public static func deriveAccountAddress(
        publicKey: Felt,
        config: AccountDerivationConfig
    ) -> DerivedAccountInfo {
        // For OpenZeppelin accounts, constructor takes [public_key]
        let constructorCalldata = [publicKey]

        // Calculate the contract address
        // deployer address is 0 for counterfactual deployment
        let address = StarknetContractAddressCalculator.calculateFrom(
            classHash: config.classHash,
            calldata: constructorCalldata,
            salt: config.salt
        )

        return DerivedAccountInfo(
            publicKey: publicKey,
            address: address,
            classHash: config.classHash,
            salt: config.salt,
            constructorCalldata: constructorCalldata
        )
    }

    /// Derive account address from a signer
    ///
    /// - Parameters:
    ///   - signer: The StarkCurveSigner containing the public key
    ///   - config: Account derivation configuration
    /// - Returns: DerivedAccountInfo with address and metadata
    public static func deriveAccountAddress(
        from signer: StarkCurveSigner,
        config: AccountDerivationConfig
    ) -> DerivedAccountInfo {
        return deriveAccountAddress(publicKey: signer.publicKey, config: config)
    }
}
