import Foundation
import BigInt
import CryptoSwift
import SHE

// MARK: - Elliptic Curve Diffie-Hellman

/// Performs ECDH key exchange to compute shared secret
/// Reference: typescript-reference/tongo-sdk/src/key.ts:5-9
///
/// - Parameters:
///   - secret: Private key scalar
///   - otherPublicKey: Other party's public key point
/// - Returns: Shared secret in uncompressed format (65 bytes)
/// - Throws: Error if computation fails
public func ECDiffieHellman(
    secret: BigInt,
    otherPublicKey: ProjectivePoint
) throws -> [UInt8] {
    // Compute shared secret: secret * otherPublicKey
    let sharedPoint = otherPublicKey.multiply(secret)

    // Return uncompressed format (0x04 + x + y) for maximum entropy
    return sharedPoint.toRawBytes(compressed: false)
}

// MARK: - Info Building

/// Builds the HKDF info parameter from Tongo contract address
/// Reference: typescript-reference/tongo-sdk/src/key.ts:11-21
///
/// INFO := TONGO_ASCII_BYTES | TONGO_ADDRESS | EXTRA_BYTES
/// - TONGO_ASCII_BYTES: "tongo" as ASCII (5 bytes)
/// - TONGO_ADDRESS: Contract address padded to 32 bytes
/// - EXTRA_BYTES: Zero padding (27 bytes)
///
/// - Parameter tongoAddress: The Tongo contract address (hex string)
/// - Returns: 64-byte info array
public func buildInfo(tongoAddress: String) -> [UInt8] {
    // "tongo" as ASCII bytes (5 bytes)
    let tongoBytes: [UInt8] = [116, 111, 110, 103, 111]  // "tongo"

    // Parse contract address and pad to 32 bytes
    let cleanHex = tongoAddress.replacingOccurrences(of: "0x", with: "")
    let paddedHex = String(repeating: "0", count: max(0, 64 - cleanHex.count)) + cleanHex
    let tongoAddressBytes = hexToBytes(paddedHex)

    // Extra zero padding (27 bytes)
    let extraBytes = [UInt8](repeating: 0, count: 27)

    // Combine: 5 + 32 + 27 = 64 bytes
    var info = [UInt8](repeating: 0, count: 64)
    info.replaceSubrange(0..<5, with: tongoBytes)
    info.replaceSubrange(5..<37, with: tongoAddressBytes)
    info.replaceSubrange(37..<64, with: extraBytes)

    return info
}

// MARK: - Salt Building

/// Builds the HKDF salt parameter from nonce and shared secret
/// Reference: typescript-reference/tongo-sdk/src/key.ts:23-33
///
/// - Parameters:
///   - nonce: Transfer nonce (u64)
///   - sharedSecret: ECDH shared secret in uncompressed format
/// - Returns: 32-byte salt (SHA-256 hash)
/// - Throws: TongoError.invalidSharedSecret if format is invalid
public func buildSalt(nonce: BigInt, sharedSecret: [UInt8]) throws -> [UInt8] {
    // Validate shared secret is in uncompressed format
    guard sharedSecret.count == 65 && sharedSecret[0] == 0x04 else {
        throw TongoError.invalidSharedSecret
    }

    // Build hash input: 8B nonce + 64B shared secret (without 0x04 prefix)
    var hashInput = [UInt8](repeating: 0, count: 72)

    // Nonce as 8 bytes (big-endian)
    let nonceBytes = bigIntToBytesBE(nonce, length: 8)
    hashInput.replaceSubrange(0..<8, with: nonceBytes)

    // Shared secret without prefix (64 bytes)
    let secretWithoutPrefix = Array(sharedSecret[1..<65])
    hashInput.replaceSubrange(8..<72, with: secretWithoutPrefix)

    // Return SHA-256 hash (32 bytes)
    return Array(SHA2(variant: .sha256).calculate(for: hashInput))
}

// MARK: - Symmetric Key Derivation

/// Derives a symmetric encryption key using HKDF-SHA256
/// Reference: typescript-reference/tongo-sdk/src/key.ts:35-62
///
/// - Parameters:
///   - secret: ECDH shared secret (uncompressed format)
///   - nonce: Transfer nonce
///   - contractAddress: Tongo contract address
/// - Returns: 32-byte derived key for XChaCha20
/// - Throws: Error if derivation fails
public func deriveSymmetricEncryptionKey(
    secret: [UInt8],
    nonce: BigInt,
    contractAddress: String
) throws -> [UInt8] {
    // Build HKDF parameters
    let salt = try buildSalt(nonce: nonce, sharedSecret: secret)
    let info = buildInfo(tongoAddress: contractAddress)

    // Derive key using HKDF-SHA256
    let derivedKey = try hkdfSHA256(
        ikm: secret,
        salt: salt,
        info: info,
        length: 32  // XChaCha20 requires 32-byte key
    )

    return derivedKey
}

// MARK: - HKDF Implementation

/// HKDF (HMAC-based Key Derivation Function) using SHA-256
/// Reference: RFC 5869
///
/// - Parameters:
///   - ikm: Input keying material
///   - salt: Optional salt value
///   - info: Optional context and application specific information
///   - length: Length of output keying material in bytes
/// - Returns: Derived key material
/// - Throws: Error if length is invalid or derivation fails
private func hkdfSHA256(
    ikm: [UInt8],
    salt: [UInt8],
    info: [UInt8],
    length: Int
) throws -> [UInt8] {
    // HKDF has two phases: Extract and Expand

    // Phase 1: Extract - derive pseudorandom key from input keying material
    let prk = try hkdfExtract(salt: salt, ikm: ikm)

    // Phase 2: Expand - expand the PRK to the desired length
    let okm = try hkdfExpand(prk: prk, info: info, length: length)

    return okm
}

/// HKDF-Extract phase
private func hkdfExtract(salt: [UInt8], ikm: [UInt8]) throws -> [UInt8] {
    // PRK = HMAC-SHA256(salt, IKM)
    let hmac = HMAC(key: salt, variant: .sha2(.sha256))
    return try hmac.authenticate(ikm)
}

/// HKDF-Expand phase
private func hkdfExpand(prk: [UInt8], info: [UInt8], length: Int) throws -> [UInt8] {
    let hashLen = 32  // SHA-256 output length
    let n = (length + hashLen - 1) / hashLen  // Ceiling division

    guard n <= 255 else {
        throw TongoError.hkdfLengthTooLarge
    }

    var okm = [UInt8]()
    var t = [UInt8]()

    for i in 1...n {
        // T(i) = HMAC-SHA256(PRK, T(i-1) | info | i)
        let message = t + info + [UInt8(i)]
        let hmac = HMAC(key: prk, variant: .sha2(.sha256))
        t = try hmac.authenticate(message)
        okm.append(contentsOf: t)
    }

    // Return first 'length' bytes
    return Array(okm.prefix(length))
}

// MARK: - Helper Functions

/// Converts hex string to byte array
private func hexToBytes(_ hex: String) -> [UInt8] {
    var bytes = [UInt8]()
    var index = hex.startIndex

    while index < hex.endIndex {
        let nextIndex = hex.index(index, offsetBy: 2, limitedBy: hex.endIndex) ?? hex.endIndex
        let byteString = hex[index..<nextIndex]
        if let byte = UInt8(byteString, radix: 16) {
            bytes.append(byte)
        }
        index = nextIndex
    }

    return bytes
}

/// Converts BigInt to big-endian byte array with specified length
private func bigIntToBytesBE(_ value: BigInt, length: Int) -> [UInt8] {
    let data = value.serialize()
    let bytes = Array(data)

    if bytes.count >= length {
        return Array(bytes.suffix(length))
    } else {
        var padded = [UInt8](repeating: 0, count: length)
        padded.replaceSubrange((length - bytes.count)..<length, with: bytes)
        return padded
    }
}
