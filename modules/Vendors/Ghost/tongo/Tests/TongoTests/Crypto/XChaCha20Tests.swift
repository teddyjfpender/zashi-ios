import Testing
import Foundation
@testable import Tongo

/// Tests for XChaCha20-Poly1305 implementation
/// Reference: TypeScript implementation in tongo-sdk/test/unit/ae_balance.test.ts
struct XChaCha20Tests {

    /// Test XChaCha20-Poly1305 encryption/decryption roundtrip
    @Test func testEncryptionDecryptionRoundtrip() throws {
        // 32-byte key
        let key = Data([
            1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1,
            1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1
        ])

        // 24-byte nonce
        let nonce = Data([
            0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
            0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1
        ])

        // Test plaintext
        let plaintext = Data("Hello, XChaCha20!".utf8)

        let cipher = try XChaCha20Poly1305(key: key)
        let ciphertext = try cipher.encrypt(plaintext, nonce: nonce)
        let decrypted = try cipher.decrypt(ciphertext, nonce: nonce)

        #expect(decrypted == plaintext)
    }

    /// Test that encryption with same key but different nonce produces different ciphertext
    @Test func testDifferentNoncesProduceDifferentCiphertext() throws {
        let key = Data(repeating: 1, count: 32)
        let plaintext = Data("test message".utf8)

        let nonce1 = Data(repeating: 0, count: 23) + Data([1])
        let nonce2 = Data(repeating: 0, count: 23) + Data([2])

        let cipher = try XChaCha20Poly1305(key: key)
        let ciphertext1 = try cipher.encrypt(plaintext, nonce: nonce1)
        let ciphertext2 = try cipher.encrypt(plaintext, nonce: nonce2)

        #expect(ciphertext1 != ciphertext2)
    }

    /// Test key size validation
    @Test func testInvalidKeySize() {
        let shortKey = Data(repeating: 1, count: 16)  // Too short
        let longKey = Data(repeating: 1, count: 48)   // Too long

        #expect(throws: CryptoError.invalidKeySize) {
            _ = try XChaCha20Poly1305(key: shortKey)
        }

        #expect(throws: CryptoError.invalidKeySize) {
            _ = try XChaCha20Poly1305(key: longKey)
        }
    }

    /// Test nonce size validation
    @Test func testInvalidNonceSize() throws {
        let key = Data(repeating: 1, count: 32)
        let cipher = try XChaCha20Poly1305(key: key)
        let plaintext = Data("test".utf8)

        let shortNonce = Data(repeating: 0, count: 12)  // ChaCha20 nonce, not XChaCha20
        let longNonce = Data(repeating: 0, count: 32)   // Too long

        #expect(throws: CryptoError.invalidNonceSize) {
            _ = try cipher.encrypt(plaintext, nonce: shortNonce)
        }

        #expect(throws: CryptoError.invalidNonceSize) {
            _ = try cipher.encrypt(plaintext, nonce: longNonce)
        }
    }

    /// Test ciphertext includes authentication tag (16 bytes longer than plaintext)
    @Test func testCiphertextIncludesTag() throws {
        let key = Data(repeating: 1, count: 32)
        let nonce = Data(repeating: 0, count: 24)
        let plaintext = Data("test message".utf8)

        let cipher = try XChaCha20Poly1305(key: key)
        let ciphertext = try cipher.encrypt(plaintext, nonce: nonce)

        // Ciphertext should be plaintext + 16 byte Poly1305 tag
        #expect(ciphertext.count == plaintext.count + 16)
    }

    /// Test tampering detection
    @Test func testTamperingDetection() throws {
        let key = Data(repeating: 1, count: 32)
        let nonce = Data(repeating: 0, count: 24)
        let plaintext = Data("important message".utf8)

        let cipher = try XChaCha20Poly1305(key: key)
        var ciphertext = try cipher.encrypt(plaintext, nonce: nonce)

        // Tamper with ciphertext
        ciphertext[0] ^= 0xFF

        // Decryption should fail
        #expect(throws: (any Error).self) {
            _ = try cipher.decrypt(ciphertext, nonce: nonce)
        }
    }
}
