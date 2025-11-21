import Testing
import BigInt
import CryptoSwift
@testable import Tongo
@testable import SHE

/**
 * Key Derivation Tests
 * Validates ECDH + HKDF key derivation
 * Reference: typescript-reference/tongo-sdk/src/key.ts
 */

struct KeyTests {

    // MARK: - ECDH Tests

    /// Test ECDH shared secret generation
    @Test func ecdhGeneratesSharedSecret() throws {
        // Alice's private key
        let alicePrivate = BigInt(12345)
        let alicePublic = GENERATOR.multiply(alicePrivate)

        // Bob's private key
        let bobPrivate = BigInt(67890)
        let bobPublic = GENERATOR.multiply(bobPrivate)

        // Alice computes shared secret using Bob's public key
        let aliceShared = try ECDiffieHellman(secret: alicePrivate, otherPublicKey: bobPublic)

        // Bob computes shared secret using Alice's public key
        let bobShared = try ECDiffieHellman(secret: bobPrivate, otherPublicKey: alicePublic)

        // Shared secrets should match
        #expect(aliceShared == bobShared)
    }

    /// Test ECDH returns uncompressed format (65 bytes)
    @Test func ecdhReturnsUncompressedFormat() throws {
        let privateKey = BigInt(99999)
        let otherPublic = GENERATOR.multiply(BigInt(11111))

        let sharedSecret = try ECDiffieHellman(secret: privateKey, otherPublicKey: otherPublic)

        // Uncompressed format: 65 bytes (0x04 + 32B x + 32B y)
        #expect(sharedSecret.count == 65)
        #expect(sharedSecret[0] == 0x04)
    }

    /// Test ECDH determinism
    @Test func ecdhIsDeterministic() throws {
        let privateKey = BigInt(55555)
        let otherPublic = GENERATOR.multiply(BigInt(77777))

        let shared1 = try ECDiffieHellman(secret: privateKey, otherPublicKey: otherPublic)
        let shared2 = try ECDiffieHellman(secret: privateKey, otherPublicKey: otherPublic)

        #expect(shared1 == shared2)
    }

    // MARK: - Info Building Tests

    /// Test buildInfo creates 64-byte info string
    /// Reference: key.ts:11-21
    @Test func buildInfoCreates64Bytes() {
        let tongoAddress = "0x123abc"
        let info = buildInfo(tongoAddress: tongoAddress)

        // Should be 64 bytes: 5B "tongo" + 32B address + 27B padding
        #expect(info.count == 64)
    }

    /// Test buildInfo starts with "tongo" ASCII bytes
    @Test func buildInfoStartsWithTongoAscii() {
        let tongoAddress = "0x0"
        let info = buildInfo(tongoAddress: tongoAddress)

        // "tongo" = [116, 111, 110, 103, 111]
        #expect(info[0] == 116)  // 't'
        #expect(info[1] == 111)  // 'o'
        #expect(info[2] == 110)  // 'n'
        #expect(info[3] == 103)  // 'g'
        #expect(info[4] == 111)  // 'o'
    }

    /// Test buildInfo pads address correctly
    @Test func buildInfoPadsAddress() {
        let tongoAddress = "0x1"
        let info = buildInfo(tongoAddress: tongoAddress)

        // Address starts at byte 5, should be 32 bytes
        let addressBytes = Array(info[5..<37])
        #expect(addressBytes.count == 32)
    }

    // MARK: - Salt Building Tests

    /// Test buildSalt creates 32-byte salt
    /// Reference: key.ts:23-33
    @Test func buildSaltCreates32Bytes() throws {
        let nonce = BigInt(123)
        let sharedSecret = try createUncompressedPoint()

        let salt = try buildSalt(nonce: nonce, sharedSecret: sharedSecret)

        // SHA-256 produces 32 bytes
        #expect(salt.count == 32)
    }

    /// Test buildSalt validates shared secret format
    @Test func buildSaltValidatesSharedSecretFormat() throws {
        let nonce = BigInt(123)
        // Invalid shared secret (not uncompressed format)
        var invalidSecret = [UInt8](repeating: 0, count: 65)
        invalidSecret[0] = 0x02  // Compressed format prefix

        #expect(throws: TongoError.invalidSharedSecret) {
            _ = try buildSalt(nonce: nonce, sharedSecret: invalidSecret)
        }
    }

    /// Test buildSalt is deterministic
    @Test func buildSaltIsDeterministic() throws {
        let nonce = BigInt(999)
        let sharedSecret = try createUncompressedPoint()

        let salt1 = try buildSalt(nonce: nonce, sharedSecret: sharedSecret)
        let salt2 = try buildSalt(nonce: nonce, sharedSecret: sharedSecret)

        #expect(salt1 == salt2)
    }

    /// Test buildSalt produces different outputs for different nonces
    @Test func buildSaltDifferentForDifferentNonces() throws {
        let sharedSecret = try createUncompressedPoint()

        let salt1 = try buildSalt(nonce: BigInt(1), sharedSecret: sharedSecret)
        let salt2 = try buildSalt(nonce: BigInt(2), sharedSecret: sharedSecret)

        #expect(salt1 != salt2)
    }

    // MARK: - Symmetric Key Derivation Tests

    /// Test deriveSymmetricEncryptionKey produces 32-byte key
    /// Reference: key.ts:35-62
    @Test func deriveSymmetricEncryptionKeyProduces32Bytes() throws {
        let secret = try createUncompressedPoint()
        let nonce = BigInt(1)
        let contractAddress = "0x123abc"

        let key = try deriveSymmetricEncryptionKey(
            secret: secret,
            nonce: nonce,
            contractAddress: contractAddress
        )

        // XChaCha20 requires 32-byte key
        #expect(key.count == 32)
    }

    /// Test deriveSymmetricEncryptionKey is deterministic
    @Test func deriveSymmetricEncryptionKeyIsDeterministic() throws {
        let secret = try createUncompressedPoint()
        let nonce = BigInt(42)
        let contractAddress = "0xdeadbeef"

        let key1 = try deriveSymmetricEncryptionKey(
            secret: secret,
            nonce: nonce,
            contractAddress: contractAddress
        )
        let key2 = try deriveSymmetricEncryptionKey(
            secret: secret,
            nonce: nonce,
            contractAddress: contractAddress
        )

        #expect(key1 == key2)
    }

    /// Test deriveSymmetricEncryptionKey produces different keys for different nonces
    @Test func deriveSymmetricEncryptionKeyDifferentForDifferentNonces() throws {
        let secret = try createUncompressedPoint()
        let contractAddress = "0xabc123"

        let key1 = try deriveSymmetricEncryptionKey(
            secret: secret,
            nonce: BigInt(1),
            contractAddress: contractAddress
        )
        let key2 = try deriveSymmetricEncryptionKey(
            secret: secret,
            nonce: BigInt(2),
            contractAddress: contractAddress
        )

        #expect(key1 != key2)
    }

    /// Test deriveSymmetricEncryptionKey produces different keys for different contract addresses
    @Test func deriveSymmetricEncryptionKeyDifferentForDifferentAddresses() throws {
        let secret = try createUncompressedPoint()
        let nonce = BigInt(100)

        let key1 = try deriveSymmetricEncryptionKey(
            secret: secret,
            nonce: nonce,
            contractAddress: "0x111"
        )
        let key2 = try deriveSymmetricEncryptionKey(
            secret: secret,
            nonce: nonce,
            contractAddress: "0x222"
        )

        #expect(key1 != key2)
    }

    /// Test end-to-end key derivation and encryption
    @Test func endToEndKeyDerivationAndEncryption() throws {
        // Alice and Bob scenario
        let alicePrivate = BigInt(12345)
        let alicePublic = GENERATOR.multiply(alicePrivate)

        let bobPrivate = BigInt(67890)
        let bobPublic = GENERATOR.multiply(bobPrivate)

        // Alice derives shared secret with Bob's public key
        let aliceShared = try ECDiffieHellman(secret: alicePrivate, otherPublicKey: bobPublic)

        // Bob derives shared secret with Alice's public key
        let bobShared = try ECDiffieHellman(secret: bobPrivate, otherPublicKey: alicePublic)

        // Both derive the same encryption key
        let nonce = BigInt(1)
        let contractAddress = "0x123"

        let aliceKey = try deriveSymmetricEncryptionKey(
            secret: aliceShared,
            nonce: nonce,
            contractAddress: contractAddress
        )
        let bobKey = try deriveSymmetricEncryptionKey(
            secret: bobShared,
            nonce: nonce,
            contractAddress: contractAddress
        )

        // Keys should match
        #expect(aliceKey == bobKey)

        // Alice encrypts a balance
        let aliceCipher = try AEChaCha(key: aliceKey)
        let balance = BigInt(1000)
        let encrypted = try aliceCipher.encryptBalance(balance)

        // Bob decrypts the balance
        let bobCipher = try AEChaCha(key: bobKey)
        let decrypted = try bobCipher.decryptBalance(encrypted)

        #expect(decrypted == balance)
    }

    // MARK: - Helper Functions

    /// Creates an uncompressed point for testing
    private func createUncompressedPoint() throws -> [UInt8] {
        let point = GENERATOR.multiply(BigInt(12345))
        return point.toRawBytes(compressed: false)
    }
}
