import Foundation
import BigInt
import Crypto
import SHE

// MARK: - Point Parsing

/// Parse a hex string public key to a ProjectivePoint
/// Reference: @scure/starknet Point.fromHex
///
/// Supports both compressed (33 bytes) and uncompressed (65 bytes) formats:
/// - Compressed: 0x02 or 0x03 prefix + 32-byte x-coordinate
/// - Uncompressed: 0x04 prefix + 32-byte x + 32-byte y
///
/// - Parameter hex: Hex string (with or without 0x prefix)
/// - Returns: ProjectivePoint
/// - Throws: TongoError.invalidPublicKey if parsing fails
func parsePublicKey(_ hex: String) throws -> ProjectivePoint {
    // Remove 0x prefix if present
    let cleanHex = hex.hasPrefix("0x") ? String(hex.dropFirst(2)) : hex

    // Convert to bytes
    guard let bytes = Data(hex: cleanHex) else {
        throw TongoError.invalidPublicKey
    }

    guard bytes.count >= 1 else {
        throw TongoError.invalidPublicKey
    }

    let prefix = bytes[0]

    // Uncompressed format: 0x04 || x (32 bytes) || y (32 bytes)
    if prefix == 0x04 {
        guard bytes.count == 65 else {
            throw TongoError.invalidPublicKey
        }

        let xBytes = bytes[1..<33]
        let yBytes = bytes[33..<65]

        guard let x = BigInt(Data(xBytes).hexString, radix: 16),
              let y = BigInt(Data(yBytes).hexString, radix: 16) else {
            throw TongoError.invalidPublicKey
        }

        return ProjectivePoint(x: x, y: y, z: 1)
    }

    // Compressed format: 0x02/0x03 || x (32 bytes)
    if prefix == 0x02 || prefix == 0x03 {
        guard bytes.count == 33 else {
            throw TongoError.invalidPublicKey
        }

        let xBytes = bytes[1..<33]
        guard let x = BigInt(Data(xBytes).hexString, radix: 16) else {
            throw TongoError.invalidPublicKey
        }

        // Compute y from x using curve equation: y² = x³ + ax + b
        let x3 = StarkCurve.fieldMul(StarkCurve.fieldMul(x, x), x)
        let ax = StarkCurve.fieldMul(StarkCurve.a, x)
        let ySquared = StarkCurve.fieldAdd(StarkCurve.fieldAdd(x3, ax), StarkCurve.b)

        // Compute square root (Tonelli-Shanks would be needed for general case,
        // but for Stark curve we can use the fact that p ≡ 3 (mod 4))
        // So sqrt(a) = a^((p+1)/4) mod p
        let p = StarkCurve.fieldPrime
        let exponent = (p + 1) / 4
        var y = ySquared.power(exponent, modulus: p)

        // Choose the correct root based on prefix
        let isYOdd = (y & 1) == 1
        let prefixIndicatesOdd = (prefix == 0x03)

        if isYOdd != prefixIndicatesOdd {
            y = StarkCurve.fieldNeg(y)
        }

        return ProjectivePoint(x: x, y: y, z: 1)
    }

    throw TongoError.invalidPublicKey
}

/// Convert a ProjectivePoint to uncompressed format (65 bytes)
/// Reference: @scure/starknet Point.toRawBytes(false)
///
/// Format: 0x04 || x (32 bytes, big-endian) || y (32 bytes, big-endian)
///
/// - Parameter point: The point to convert
/// - Returns: 65-byte Data in uncompressed format
func pointToUncompressedBytes(_ point: ProjectivePoint) -> Data {
    let affine = point.toAffine()

    var result = Data(count: 65)
    result[0] = 0x04  // Uncompressed prefix

    // X coordinate (32 bytes, big-endian)
    let xData = bigIntToDataBE(affine.x, length: 32)
    result.replaceSubrange(1..<33, with: xData)

    // Y coordinate (32 bytes, big-endian)
    let yData = bigIntToDataBE(affine.y, length: 32)
    result.replaceSubrange(33..<65, with: yData)

    return result
}

// MARK: - ECDH

/// Elliptic Curve Diffie-Hellman key exchange on the Stark curve
/// Reference: typescript-reference/tongo-sdk/src/key.ts:5-9
///
/// Computes the shared secret: otherPublicKey * secret
/// Returns uncompressed format (65 bytes) for maximum entropy
///
/// - Parameters:
///   - secret: Private key scalar
///   - otherPublicKey: Public key as hex string (compressed or uncompressed)
/// - Returns: Shared secret as 65-byte Data (uncompressed point)
/// - Throws: TongoError.invalidPublicKey if public key is malformed
public func ECDiffieHellman(secret: BigInt, otherPublicKey: String) throws -> Data {
    // Parse the other party's public key
    let pubKeyPoint = try parsePublicKey(otherPublicKey)

    // Perform scalar multiplication: sharedPoint = otherPublicKey * secret
    let sharedPoint = pubKeyPoint.multiply(secret)

    // Return in uncompressed format (65 bytes) for entropy
    return pointToUncompressedBytes(sharedPoint)
}

// MARK: - Salt and Info Building

/// Build the salt for HKDF from nonce and shared secret
/// Reference: typescript-reference/tongo-sdk/src/key.ts:23-33
///
/// Format: SHA256(nonce_bytes || shared_secret[1:])
/// - nonce_bytes: 8 bytes, big-endian u64
/// - shared_secret[1:]: Skip first byte (0x04 prefix), use remaining 64 bytes
///
/// - Parameters:
///   - nonce: Transfer nonce (u64)
///   - sharedSecret: Shared secret from ECDH (65 bytes uncompressed)
/// - Returns: 32-byte salt
/// - Throws: TongoError.invalidSharedSecret if format is wrong
public func buildSalt(nonce: UInt64, sharedSecret: Data) throws -> Data {
    // Verify shared secret starts with 0x04 (uncompressed format)
    guard sharedSecret.count == 65, sharedSecret[0] == 0x04 else {
        throw TongoError.invalidSharedSecret
    }

    // Build hash input: 8 bytes nonce + 64 bytes shared secret (skip 0x04 prefix)
    var hashInput = Data(count: 72)

    // Nonce as big-endian 8 bytes
    var nonceBE = nonce.bigEndian
    let nonceData = Data(bytes: &nonceBE, count: 8)
    hashInput.replaceSubrange(0..<8, with: nonceData)

    // Shared secret without prefix (64 bytes)
    let secretWithoutPrefix = sharedSecret.suffix(64)
    hashInput.replaceSubrange(8..<72, with: secretWithoutPrefix)

    // Return SHA-256 hash
    return Data(SHA256.hash(data: hashInput))
}

/// Build the info parameter for HKDF from contract address
/// Reference: typescript-reference/tongo-sdk/src/key.ts:11-21
///
/// Format: "tongo" (5 bytes) || contract_address (32 bytes) || zeros (27 bytes)
/// Total: 64 bytes
///
/// - Parameter contractAddress: Tongo contract address as hex string
/// - Returns: 64-byte info parameter
/// - Throws: TongoError.invalidContractAddress if address is malformed
public func buildInfo(contractAddress: String) throws -> Data {
    var info = Data(count: 64)

    // "tongo" ASCII bytes: [116, 111, 110, 103, 111]
    let tongoBytes = Data([116, 111, 110, 103, 111])
    info.replaceSubrange(0..<5, with: tongoBytes)

    // Contract address (32 bytes, zero-padded)
    let cleanHex = contractAddress.hasPrefix("0x")
        ? String(contractAddress.dropFirst(2))
        : contractAddress

    // Pad to 64 hex chars (32 bytes)
    let paddedHex = cleanHex.leftPadding(toLength: 64, withPad: "0")

    guard let addressBytes = Data(hex: paddedHex), addressBytes.count == 32 else {
        throw TongoError.invalidContractAddress
    }

    info.replaceSubrange(5..<37, with: addressBytes)

    // Remaining 27 bytes are already zeros from initialization

    return info
}

// MARK: - HKDF

/// Derive a symmetric encryption key using HKDF-SHA256
/// Reference: typescript-reference/tongo-sdk/src/key.ts:35-62
///
/// Uses HKDF (HMAC-based Key Derivation Function) with:
/// - Hash: SHA-256
/// - Salt: buildSalt(nonce, sharedSecret)
/// - Info: buildInfo(contractAddress)
/// - Output length: 32 bytes (256 bits for XChaCha20)
///
/// - Parameters:
///   - secret: Shared secret from ECDH (65 bytes)
///   - nonce: Transfer nonce (u64)
///   - contractAddress: Tongo contract address
/// - Returns: 32-byte derived key
/// - Throws: TongoError if derivation fails
public func deriveSymmetricKey(secret: Data, nonce: UInt64, contractAddress: String) throws -> Data {
    let salt = try buildSalt(nonce: nonce, sharedSecret: secret)
    let info = try buildInfo(contractAddress: contractAddress)

    // Use CryptoKit's HKDF
    let inputKeyMaterial = SymmetricKey(data: secret)
    let derivedKey = HKDF<SHA256>.deriveKey(
        inputKeyMaterial: inputKeyMaterial,
        salt: salt,
        info: info,
        outputByteCount: 32
    )

    // Extract raw bytes from SymmetricKey
    return derivedKey.withUnsafeBytes { Data($0) }
}

// MARK: - Helper Functions

/// Convert BigInt to Data with specified length (big-endian)
private func bigIntToDataBE(_ value: BigInt, length: Int) -> Data {
    let bytes = value.serialize()
    var data = Data(bytes)

    if data.count >= length {
        return Data(data.suffix(length))
    } else {
        // Pad with leading zeros
        var padded = Data(count: length)
        padded.replaceSubrange((length - data.count)..<length, with: data)
        return padded
    }
}

// MARK: - Data Hex Extension

extension Data {
    /// Initialize Data from hex string
    init?(hex: String) {
        let len = hex.count
        guard len % 2 == 0 else { return nil }

        var data = Data(capacity: len / 2)
        var i = hex.startIndex

        while i < hex.endIndex {
            let j = hex.index(i, offsetBy: 2)
            let bytes = hex[i..<j]
            guard let byte = UInt8(bytes, radix: 16) else { return nil }
            data.append(byte)
            i = j
        }

        self = data
    }

    /// Convert Data to hex string
    var hexString: String {
        map { String(format: "%02x", $0) }.joined()
    }
}

// MARK: - String Padding Extension

extension String {
    /// Left-pad string to specified length
    func leftPadding(toLength: Int, withPad character: Character) -> String {
        if self.count >= toLength {
            return self
        }
        return String(repeating: character, count: toLength - self.count) + self
    }
}
