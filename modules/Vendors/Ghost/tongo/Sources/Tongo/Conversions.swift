import Foundation
import BigInt
import Starknet
import SHE
import Base58Swift

// MARK: - Cipher Balance Creation

/// Creates an ElGamal encrypted balance
/// Reference: typescript-reference/tongo-sdk/src/types.ts:39-52
///
/// - Parameters:
///   - y: Public key point
///   - amount: Balance to encrypt
///   - random: Random nonce
/// - Returns: CipherBalance with L and R points
public func createCipherBalance(
    y: ProjectivePoint,
    amount: BigInt,
    random: BigInt
) -> CipherBalance {
    if amount == 0 {
        let L = y.multiplyUnsafe(random)
        let R = GENERATOR.multiply(random)
        return CipherBalance(L: L, R: R)
    }
    let L = GENERATOR.multiply(amount).add(y.multiplyUnsafe(random))
    let R = GENERATOR.multiply(random)
    return CipherBalance(L: L, R: R)
}

// MARK: - Point Conversions

/// Converts a StarkPoint to a ProjectivePoint
/// Reference: typescript-reference/tongo-sdk/src/types.ts:71-73
///
/// - Parameter point: The StarkPoint with x and y coordinates
/// - Returns: ProjectivePoint in projective coordinates
/// - Throws: Error if coordinates are invalid
public func starkPointToProjectivePoint(_ point: StarkPoint) throws -> ProjectivePoint {
    // ProjectivePoint constructor validates the point is on the curve
    return ProjectivePoint(x: point.x, y: point.y, z: 1)
}

/// Converts a ProjectivePoint to a StarkPoint
/// Reference: typescript-reference/tongo-sdk/src/types.ts:80-83
///
/// - Parameter p: The ProjectivePoint to convert
/// - Returns: StarkPoint with affine coordinates
public func projectivePointToStarkPoint(_ p: ProjectivePoint) -> StarkPoint {
    let affine = p.toAffine()
    return StarkPoint(x: affine.x, y: affine.y)
}

// MARK: - Public Key Derivation

/// Derives a public key from a private key
/// Reference: typescript-reference/tongo-sdk/src/types.ts:96-98
///
/// - Parameter privateKey: The private key scalar
/// - Returns: Public key as a StarkPoint (y = g^x)
public func derivePublicKey(_ privateKey: BigInt) -> PubKey {
    return projectivePointToStarkPoint(GENERATOR.multiply(privateKey))
}

// MARK: - Public Key Encoding

/// Converts a public key to hex format (compressed)
/// Reference: typescript-reference/tongo-sdk/src/types.ts:105-108
///
/// - Parameter pub: The public key to convert
/// - Returns: Hex string representation
public func pubKeyAffineToHex(_ pub: PubKey) throws -> String {
    let point = try starkPointToProjectivePoint(pub)
    let bytes = point.toRawBytes(compressed: true)
    return bytes.map { String(format: "%02x", $0) }.joined()
}

/// Converts a public key to base58 format (compressed)
/// Reference: typescript-reference/tongo-sdk/src/types.ts:115-118
///
/// - Parameter pub: The public key to convert
/// - Returns: TongoAddress (base58 encoded)
public func pubKeyAffineToBase58(_ pub: PubKey) throws -> TongoAddress {
    let point = try starkPointToProjectivePoint(pub)
    let bytes = point.toRawBytes(compressed: true)
    let base58String = Base58.base58Encode(bytes)
    return TongoAddress(base58String)
}

/// Converts a base58 string to affine coordinates
/// Reference: typescript-reference/tongo-sdk/src/types.ts:125-128
///
/// - Parameter b58string: The base58 encoded string
/// - Returns: Affine coordinates as StarkPoint
/// - Throws: Error if decoding fails
public func pubKeyBase58ToAffine(_ b58string: String) throws -> StarkPoint {
    guard let bytes = Base58.base58Decode(b58string) else {
        throw TongoError.invalidBase58Encoding
    }
    let hexString = bytes.map { String(format: "%02x", $0) }.joined()
    let point = try ProjectivePoint.fromHex(hexString)
    return StarkPoint(x: point.x, y: point.y)
}

/// Converts a base58 string to hex format
/// Reference: typescript-reference/tongo-sdk/src/types.ts:135-138
///
/// - Parameter b58string: The base58 encoded string
/// - Returns: Hex string
/// - Throws: Error if decoding fails
public func pubKeyBase58ToHex(_ b58string: String) throws -> String {
    guard let bytes = Base58.base58Decode(b58string) else {
        throw TongoError.invalidBase58Encoding
    }
    return bytes.map { String(format: "%02x", $0) }.joined()
}

// MARK: - Cipher Balance Parsing

/// Converts a pair of StarkPoints to a CipherBalance
/// Reference: typescript-reference/tongo-sdk/src/types.ts:147-152
///
/// - Parameters:
///   - L: The left point
///   - R: The right point
/// - Returns: CipherBalance
/// - Throws: Error if points are invalid
public func parseCipherBalance(L: StarkPoint, R: StarkPoint) throws -> CipherBalance {
    return CipherBalance(
        L: try starkPointToProjectivePoint(L),
        R: try starkPointToProjectivePoint(R)
    )
}

// MARK: - Prefix Computation

/// Computes a prefix hash from a sequence of values
/// Matches Cairo compute_prefix function
/// Reference: typescript-reference/tongo-sdk/src/types.ts:60-62
///
/// - Parameter seq: Array of BigInt values to hash
/// - Returns: Poseidon hash result
public func computePrefix(_ seq: [BigInt]) -> BigInt {
    // Convert to Felt array and hash with Poseidon
    let felts = seq.map { Felt($0)! }
    let hash = StarknetPoseidon.poseidonHash(felts)
    return BigInt(hash.toHex().replacingOccurrences(of: "0x", with: ""), radix: 16) ?? BigInt(0)
}

// MARK: - CipherBalance Decryption

/// Decrypts a CipherBalance using brute force (tries balance from 0 to 2^32)
/// Reference: typescript-reference/tongo-sdk/src/utils.ts:57-80
///
/// This function decrypts an ElGamal ciphertext by computing b from L = g^b * y^r.
/// Given the secret key x (where y = g^x), we compute:
///   L - R^x = g^b * y^r - (g^r)^x = g^b * y^r - y^r = g^b
/// Then brute force to find b such that g^b equals the result.
///
/// - Parameters:
///   - privateKey: The secret key x
///   - L: Left component of CipherBalance
///   - R: Right component of CipherBalance
/// - Returns: The decrypted balance
/// - Throws: TongoError.decryptionFailed if balance > 2^32
public func decipherCipherBalance(
    privateKey: BigInt,
    L: ProjectivePoint,
    R: ProjectivePoint
) throws -> BigInt {
    // Compute R^x
    let Rx = R.multiply(privateKey)

    // Check if balance is 0: g^0 = identity, so L == R^x
    if Rx.equals(L) {
        return BigInt(0)
    }

    // Compute g^b = L - R^x
    let g_b = L.subtract(Rx)

    // Brute force: try each value from 1 to 2^32
    var b = BigInt(1)
    var temp = GENERATOR

    if temp.equals(g_b) {
        return BigInt(1)
    }

    let maxBalance = BigInt(2).power(32)
    while b < maxBalance {
        b = b + 1
        temp = temp.add(GENERATOR)
        if temp.equals(g_b) {
            return b
        }
    }

    throw TongoError.decryptionFailed
}

/// Verifies that a CipherBalance correctly encrypts the expected balance
/// Reference: typescript-reference/tongo-sdk/src/utils.ts:91-100
///
/// Given a private key x and expected balance, verifies that the CipherBalance
/// (L, R) is a valid encryption of that balance for public key y = g^x.
///
/// Verification: L - R^x should equal g^balance
///
/// - Parameters:
///   - privateKey: The secret key x
///   - balance: The expected balance
///   - L: Left component of CipherBalance
///   - R: Right component of CipherBalance
/// - Returns: true if CipherBalance is valid, false otherwise
public func assertCipherBalance(
    privateKey: BigInt,
    balance: BigInt,
    L: ProjectivePoint,
    R: ProjectivePoint
) -> Bool {
    // Compute R^x
    let Rx = R.multiply(privateKey)

    // Compute L - R^x, which should equal g^balance
    let g_b = L.subtract(Rx)

    // Check if g^b equals g^balance
    return g_b.equals(GENERATOR.multiplyUnsafe(balance))
}

// MARK: - Error Types

public enum TongoError: Error {
    case invalidBase58Encoding
    case invalidPublicKey
    case invalidPoint
    case invalidKeyLength
    case invalidNonceLength
    case balanceTooLarge
    case encryptionFailed
    case decryptionFailed
    case malformedPlaintext
    case malformedCiphertext
    case authenticationFailed
    case invalidKeyOrNonce
    case invalidSharedSecret
    case invalidContractAddress
    case hkdfLengthTooLarge
    case invalidStoredBalance
    case proofVerificationFailed
}
