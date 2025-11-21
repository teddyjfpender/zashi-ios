import Testing
import BigInt
import CryptoSwift
@testable import Tongo

/**
 * AEBalance Tests
 * Validates authenticated encryption with XChaCha20-Poly1305
 * Reference: typescript-reference/tongo-sdk/test/unit/ae_balance.test.ts
 */

struct AEBalanceTests {

    // MARK: - Conversion Tests

    /// Test encoding AEBalance to bytes (64B ciphertext, 24B nonce)
    /// Reference: ae_balance.test.ts:5-20
    @Test func aeHintToBytesEncoding() {
        let aeBalance = AEBalance(
            ciphertext: BigInt(0xcafe),
            nonce: BigInt(2).power(192) - 2
        )

        let aeBytes = AEHintToBytes(aeBalance)

        // Ciphertext should be 64 bytes with 0xcafe at the end
        #expect(aeBytes.ciphertext.count == 64)
        #expect(aeBytes.ciphertext[62] == 0xca)
        #expect(aeBytes.ciphertext[63] == 0xfe)

        // Nonce should be 24 bytes with all 0xff except last byte 0xfe
        #expect(aeBytes.nonce.count == 24)
        for i in 0..<23 {
            #expect(aeBytes.nonce[i] == 0xff)
        }
        #expect(aeBytes.nonce[23] == 0xfe)
    }

    /// Test decoding bytes to AEBalance
    /// Reference: ae_balance.test.ts:22-31
    @Test func bytesToAeHintDecoding() {
        var nonceBytes = [UInt8](repeating: 0, count: 24)
        nonceBytes[22] = 0xa6
        nonceBytes[23] = 0xfe

        let aeBytes = AEBalanceBytes(
            ciphertext: [0xca, 0xfe],
            nonce: nonceBytes
        )

        let aeBalance = bytesToAEHint(aeBytes)

        #expect(aeBalance.ciphertext == BigInt(0xcafe))
        #expect(aeBalance.nonce == BigInt(0xa6fe))
    }

    // MARK: - AEChaCha Construction Tests

    /// Test AEChaCha constructs correctly with 32-byte key
    /// Reference: ae_balance.test.ts:35-42
    @Test func aeChaChaConstructsCorrectly() throws {
        let privateKey = [UInt8](repeating: 1, count: 32)
        let aeChaCha = try AEChaCha(key: privateKey)

        #expect(aeChaCha.key == privateKey)
    }

    /// Test AEChaCha throws on incorrect key length
    /// Reference: ae_balance.test.ts:44-53
    @Test func aeChaChaThrowsOnInvalidKeyLength() {
        // Test shorter key
        let privateKeyShorter = [UInt8](repeating: 1, count: 8)
        #expect(throws: TongoError.invalidKeyLength) {
            _ = try AEChaCha(key: privateKeyShorter)
        }

        // Test longer key
        let privateKeyLonger = [UInt8](repeating: 1, count: 40)
        #expect(throws: TongoError.invalidKeyLength) {
            _ = try AEChaCha(key: privateKeyLonger)
        }
    }

    // MARK: - Encryption Property Tests

    /// Test ciphertext has correct properties (length, type)
    /// Reference: ae_balance.test.ts:55-66
    @Test func ciphertextHasCorrectProperties() throws {
        let privateKey = [UInt8](repeating: 1, count: 32)
        let aeChaCha = try AEChaCha(key: privateKey)
        let cleartext = BigInt(55555)

        let encrypted = try aeChaCha.encryptBalance(cleartext)

        // Verify lengths
        #expect(encrypted.nonce.count == 24)  // XChaCha20 nonce is 192 bits
        #expect(encrypted.ciphertext.count == 64)  // 512 bits = 16B tag + 48B encrypted
    }

    /// Test cleartext encrypts differently every time (due to random nonce)
    /// Reference: ae_balance.test.ts:68-78
    @Test func cleartextEncryptsDifferentlyEachTime() throws {
        let privateKey = [UInt8](repeating: 1, count: 32)
        let aeChaCha = try AEChaCha(key: privateKey)
        let cleartext = BigInt(55555)

        let encrypted1 = try aeChaCha.encryptBalance(cleartext)
        let encrypted2 = try aeChaCha.encryptBalance(cleartext)

        // Nonces should be different (random)
        #expect(encrypted1.nonce != encrypted2.nonce)
        // Ciphertexts should be different (due to different nonces)
        #expect(encrypted1.ciphertext != encrypted2.ciphertext)
    }

    /// Test encrypt/decrypt round-trip
    /// Reference: ae_balance.test.ts:80-89
    @Test func encryptDecryptRoundTrip() throws {
        let privateKey = [UInt8](repeating: 1, count: 32)
        let aeChaCha = try AEChaCha(key: privateKey)
        let cleartext = BigInt(55555)

        let encrypted = try aeChaCha.encryptBalance(cleartext)
        let decrypted = try aeChaCha.decryptBalance(encrypted)

        #expect(decrypted == cleartext)
    }
}
