import Foundation
import BigInt
import CryptoSwift

// MARK: - AEBalance Types

/// The AEBalance represents a symmetrically encrypted balance using authenticated
/// encryption. This interface represents the upstream values found in the
/// contract, which are stored as numbers, although they must be interpreted
/// as bytes.
/// Reference: typescript-reference/tongo-sdk/src/ae_balance.ts:14-17
public struct AEBalance: Equatable, Sendable {
    public let ciphertext: BigInt  // Cairo.U512 (64 bytes)
    public let nonce: BigInt        // Cairo.U256 (but only 24 bytes used for XChaCha20)

    public init(ciphertext: BigInt, nonce: BigInt) {
        self.ciphertext = ciphertext
        self.nonce = nonce
    }
}

/// Byte representation of AEBalance
/// Reference: typescript-reference/tongo-sdk/src/ae_balance.ts:19-22
public struct AEBalanceBytes: Equatable, Sendable {
    public let ciphertext: [UInt8]  // 64 bytes
    public let nonce: [UInt8]       // 24 bytes (XChaCha20 nonce is 192 bits)

    public init(ciphertext: [UInt8], nonce: [UInt8]) {
        self.ciphertext = ciphertext
        self.nonce = nonce
    }
}

// MARK: - Conversion Functions

/// Converts AEBalance to byte representation
/// Reference: typescript-reference/tongo-sdk/src/ae_balance.ts:24-29
///
/// - Parameter aeBalance: The AEBalance to convert
/// - Returns: AEBalanceBytes with 64-byte ciphertext and 24-byte nonce
public func AEHintToBytes(_ aeBalance: AEBalance) -> AEBalanceBytes {
    // Convert ciphertext to 64 bytes (big-endian)
    let ciphertextBytes = bigIntToBytesBE(aeBalance.ciphertext, length: 64)
    // Convert nonce to 24 bytes (big-endian) for XChaCha20
    let nonceBytes = bigIntToBytesBE(aeBalance.nonce, length: 24)

    return AEBalanceBytes(ciphertext: ciphertextBytes, nonce: nonceBytes)
}

/// Converts byte representation to AEBalance
/// Reference: typescript-reference/tongo-sdk/src/ae_balance.ts:31-36
///
/// - Parameter aeBytes: The AEBalanceBytes to convert
/// - Returns: AEBalance with BigInt values
public func bytesToAEHint(_ aeBytes: AEBalanceBytes) -> AEBalance {
    let ciphertext = bytesToBigIntBE(aeBytes.ciphertext)
    let nonce = bytesToBigIntBE(aeBytes.nonce)

    return AEBalance(ciphertext: ciphertext, nonce: nonce)
}

// MARK: - AEChaCha Class

/// XChaCha20-Poly1305 authenticated encryption for balances
/// Reference: typescript-reference/tongo-sdk/src/ae_balance.ts:60-94
public class AEChaCha {
    public let key: [UInt8]

    /// Creates an AEChaCha cipher with a 32-byte key
    ///
    /// - Parameter key: 32-byte encryption key
    /// - Throws: TongoError.invalidKeyLength if key is not 32 bytes
    public init(key: [UInt8]) throws {
        guard key.count == 32 else {
            throw TongoError.invalidKeyLength
        }
        self.key = key
    }

    /// Encrypts a balance using XChaCha20-Poly1305
    /// Reference: typescript-reference/tongo-sdk/src/ae_balance.ts:68-82
    ///
    /// The encryption format is:
    /// - 512 bits total = TAG [128] + NOISE/RESERVED [352] + BALANCE [32]
    /// - 64 bytes       = 16 B tag  + 44 B noise         + 4 B balance
    ///
    /// - Parameter balance: Balance to encrypt (must be < 2^32)
    /// - Returns: AEBalanceBytes with ciphertext and nonce
    /// - Throws: TongoError.balanceTooLarge if balance >= 2^32
    public func encryptBalance(_ balance: BigInt) throws -> AEBalanceBytes {
        // Validate balance fits in 32 bits
        guard balance < BigInt(2).power(32) else {
            throw TongoError.balanceTooLarge
        }

        // Generate random 24-byte nonce for XChaCha20
        let nonce = generateRandomBytes(24)

        // Generate 44 bytes of random noise
        let noise = generateRandomBytes(44)

        // Create 48-byte plaintext: [44 bytes noise][4 bytes balance]
        var plaintext = [UInt8](repeating: 0, count: 48)
        plaintext.replaceSubrange(0..<44, with: noise)

        // Convert balance to 4 bytes and place at end
        let balanceBytes = bigIntToBytesBE(balance, length: 4)
        plaintext.replaceSubrange(44..<48, with: balanceBytes)

        // Encrypt with XChaCha20-Poly1305
        do {
            let xchacha = try XChaCha20Poly1305(key: Data(key))
            let ciphertextData = try xchacha.encrypt(Data(plaintext), nonce: Data(nonce))

            return AEBalanceBytes(ciphertext: Array(ciphertextData), nonce: nonce)
        } catch {
            throw TongoError.encryptionFailed
        }
    }

    /// Decrypts a balance using XChaCha20-Poly1305
    /// Reference: typescript-reference/tongo-sdk/src/ae_balance.ts:84-93
    ///
    /// - Parameter aeBytes: The encrypted balance
    /// - Returns: Decrypted balance
    /// - Throws: TongoError.decryptionFailed if decryption fails or ciphertext is malformed
    public func decryptBalance(_ aeBytes: AEBalanceBytes) throws -> BigInt {
        do {
            let xchacha = try XChaCha20Poly1305(key: Data(key))
            let plaintextData = try xchacha.decrypt(Data(aeBytes.ciphertext), nonce: Data(aeBytes.nonce))
            let plaintext = Array(plaintextData)

            guard plaintext.count == 48 else {
                throw TongoError.malformedPlaintext
            }

            // Extract balance from last 4 bytes
            let balanceBytes = Array(plaintext[44..<48])
            return bytesToBigIntBE(balanceBytes)
        } catch {
            throw TongoError.decryptionFailed
        }
    }
}

// MARK: - Helper Functions

/// Generates cryptographically secure random bytes
private func generateRandomBytes(_ count: Int) -> [UInt8] {
    var bytes = [UInt8](repeating: 0, count: count)
    let result = SecRandomCopyBytes(kSecRandomDefault, count, &bytes)
    guard result == errSecSuccess else {
        fatalError("Failed to generate random bytes")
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

/// Converts byte array to BigInt (big-endian)
private func bytesToBigIntBE(_ bytes: [UInt8]) -> BigInt {
    if bytes.isEmpty {
        return BigInt(0)
    }

    var result = BigInt(0)
    for byte in bytes {
        result = result * 256 + BigInt(byte)
    }
    return result
}

