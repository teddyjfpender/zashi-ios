import Foundation
import Crypto

/// HChaCha20 is a hash function used to extend XChaCha20's 24-byte nonce
/// Reference: https://datatracker.ietf.org/doc/html/draft-irtf-cfrg-xchacha-03#section-2.2
func hChaCha20(key: Data, nonce: Data) throws -> Data {
    guard key.count == 32 else {
        throw CryptoError.invalidKeySize
    }
    guard nonce.count == 16 else {
        throw CryptoError.invalidNonceSize
    }

    // HChaCha20 constants
    let constants: [UInt32] = [0x61707865, 0x3320646e, 0x79622d32, 0x6b206574]

    // Initialize state with constants, key, and nonce
    var state = [UInt32](repeating: 0, count: 16)

    // Constants
    state[0] = constants[0]
    state[1] = constants[1]
    state[2] = constants[2]
    state[3] = constants[3]

    // Key (8 words = 32 bytes)
    for i in 0..<8 {
        let offset = i * 4
        state[4 + i] = UInt32(littleEndian: key.withUnsafeBytes { $0.load(fromByteOffset: offset, as: UInt32.self) })
    }

    // Nonce (4 words = 16 bytes)
    for i in 0..<4 {
        let offset = i * 4
        state[12 + i] = UInt32(littleEndian: nonce.withUnsafeBytes { $0.load(fromByteOffset: offset, as: UInt32.self) })
    }

    // Perform 20 rounds (10 column rounds + 10 diagonal rounds)
    for _ in 0..<10 {
        // Column rounds
        quarterRoundInPlace(&state, 0, 4, 8, 12)
        quarterRoundInPlace(&state, 1, 5, 9, 13)
        quarterRoundInPlace(&state, 2, 6, 10, 14)
        quarterRoundInPlace(&state, 3, 7, 11, 15)

        // Diagonal rounds
        quarterRoundInPlace(&state, 0, 5, 10, 15)
        quarterRoundInPlace(&state, 1, 6, 11, 12)
        quarterRoundInPlace(&state, 2, 7, 8, 13)
        quarterRoundInPlace(&state, 3, 4, 9, 14)
    }

    // Extract output: state[0..3] and state[12..15]
    var output = Data(count: 32)
    output.withUnsafeMutableBytes { ptr in
        let u32Ptr = ptr.bindMemory(to: UInt32.self)
        u32Ptr[0] = state[0].littleEndian
        u32Ptr[1] = state[1].littleEndian
        u32Ptr[2] = state[2].littleEndian
        u32Ptr[3] = state[3].littleEndian
        u32Ptr[4] = state[12].littleEndian
        u32Ptr[5] = state[13].littleEndian
        u32Ptr[6] = state[14].littleEndian
        u32Ptr[7] = state[15].littleEndian
    }

    return output
}

/// ChaCha20 quarter round operating on array indices
/// Reference: https://datatracker.ietf.org/doc/html/rfc7539#section-2.1
private func quarterRoundInPlace(_ state: inout [UInt32], _ a: Int, _ b: Int, _ c: Int, _ d: Int) {
    state[a] = state[a] &+ state[b]; state[d] ^= state[a]; state[d] = rotateLeft(state[d], by: 16)
    state[c] = state[c] &+ state[d]; state[b] ^= state[c]; state[b] = rotateLeft(state[b], by: 12)
    state[a] = state[a] &+ state[b]; state[d] ^= state[a]; state[d] = rotateLeft(state[d], by: 8)
    state[c] = state[c] &+ state[d]; state[b] ^= state[c]; state[b] = rotateLeft(state[b], by: 7)
}

/// Rotate left
private func rotateLeft(_ value: UInt32, by amount: UInt32) -> UInt32 {
    return (value << amount) | (value >> (32 - amount))
}

/// Errors for crypto operations
public enum CryptoError: Error {
    case invalidKeySize
    case invalidNonceSize
    case encryptionFailed
    case decryptionFailed
}

/// XChaCha20-Poly1305 encryption
/// Extends ChaCha20-Poly1305 to use 24-byte nonces via HChaCha20
public struct XChaCha20Poly1305 {
    public let key: Data

    public init(key: Data) throws {
        guard key.count == 32 else {
            throw CryptoError.invalidKeySize
        }
        self.key = key
    }

    /// Encrypt data with XChaCha20-Poly1305
    /// - Parameters:
    ///   - plaintext: Data to encrypt
    ///   - nonce: 24-byte nonce
    /// - Returns: Ciphertext (includes 16-byte Poly1305 tag)
    public func encrypt(_ plaintext: Data, nonce: Data) throws -> Data {
        guard nonce.count == 24 else {
            throw CryptoError.invalidNonceSize
        }

        // Split 24-byte nonce: first 16 bytes for HChaCha20, last 8 bytes + padding for ChaCha20
        let hChaChaNonce = nonce.prefix(16)
        let chachaNonceSuffix = nonce.suffix(8)

        // Derive subkey using HChaCha20
        let subkey = try hChaCha20(key: key, nonce: hChaChaNonce)

        // Build 12-byte nonce for ChaCha20: 4 zero bytes + 8 bytes from original nonce
        var chachaNonce = Data(count: 12)
        chachaNonce.replaceSubrange(4..<12, with: chachaNonceSuffix)

        // Encrypt using ChaCha20-Poly1305 with derived subkey
        let sealedBox = try ChaChaPoly.seal(plaintext, using: SymmetricKey(data: subkey), nonce: ChaChaPoly.Nonce(data: chachaNonce))

        // Return ciphertext + tag
        return sealedBox.ciphertext + sealedBox.tag
    }

    /// Decrypt data with XChaCha20-Poly1305
    /// - Parameters:
    ///   - ciphertext: Encrypted data (includes 16-byte tag at end)
    ///   - nonce: 24-byte nonce
    /// - Returns: Decrypted plaintext
    public func decrypt(_ ciphertext: Data, nonce: Data) throws -> Data {
        guard nonce.count == 24 else {
            throw CryptoError.invalidNonceSize
        }
        guard ciphertext.count >= 16 else {
            throw CryptoError.decryptionFailed
        }

        // Split 24-byte nonce
        let hChaChaNonce = nonce.prefix(16)
        let chachaNonceSuffix = nonce.suffix(8)

        // Derive subkey using HChaCha20
        let subkey = try hChaCha20(key: key, nonce: hChaChaNonce)

        // Build 12-byte nonce for ChaCha20
        var chachaNonce = Data(count: 12)
        chachaNonce.replaceSubrange(4..<12, with: chachaNonceSuffix)

        // Split ciphertext and tag
        let actualCiphertext = ciphertext.prefix(ciphertext.count - 16)
        let tag = ciphertext.suffix(16)

        // Decrypt using ChaCha20-Poly1305
        let sealedBox = try ChaChaPoly.SealedBox(nonce: ChaChaPoly.Nonce(data: chachaNonce), ciphertext: actualCiphertext, tag: tag)
        let plaintext = try ChaChaPoly.open(sealedBox, using: SymmetricKey(data: subkey))

        return plaintext
    }
}
