import Foundation
import BigInt
import Starknet
import SHE

// MARK: - Type Aliases

/// Re-export ProjectivePoint from SHE for Tongo use
/// Matches TypeScript ProjectivePoint from @fatsolutions/she
public typealias ProjectivePoint = SHE.ProjectivePoint

// MARK: - Tongo Address

/// Type-safe wrapper for Tongo addresses (base58 encoded public keys)
/// Reference: typescript-reference/tongo-sdk/src/types.ts:19
public struct TongoAddress: Hashable, Sendable {
    public let value: String

    public init(_ value: String) {
        self.value = value
    }
}

extension TongoAddress: CustomStringConvertible {
    public var description: String { value }
}

// MARK: - Stark Point

/// Wrapper for EC point coordinates
/// Reference: typescript-reference/tongo-sdk/src/types.ts:24-27
public struct StarkPoint: Equatable, Sendable {
    public let x: BigInt
    public let y: BigInt

    public init(x: BigInt, y: BigInt) {
        self.x = x
        self.y = y
    }
}

// MARK: - Public Key

/// User public key (affine coordinates)
/// Private keys are numbers x ∈ (0, CURVE_ORDER) and public keys are y = g^x
/// Reference: typescript-reference/tongo-sdk/src/types.ts:89
public typealias PubKey = StarkPoint

// MARK: - Cipher Balance

/// ElGamal encrypted balance consisting of two curve points (L, R)
/// where L = g^b * y^r and R = g^r
/// - g: generator of the Stark curve
/// - y: public key
/// - r: random value
/// - b: balance to encrypt
///
/// Reference: typescript-reference/tongo-sdk/src/types.ts:34-37
public struct CipherBalance: Equatable, Sendable {
    public let L: ProjectivePoint
    public let R: ProjectivePoint

    public init(L: ProjectivePoint, R: ProjectivePoint) {
        self.L = L
        self.R = R
    }
}

// MARK: - General Prefix Data

/// Data used for prefix computation
/// Reference: typescript-reference/tongo-sdk/src/types.ts:11-14
public struct GeneralPrefixData: Equatable, Sendable {
    public let chainId: BigInt
    public let tongoAddress: BigInt

    public init(chainId: BigInt, tongoAddress: BigInt) {
        self.chainId = chainId
        self.tongoAddress = tongoAddress
    }
}
