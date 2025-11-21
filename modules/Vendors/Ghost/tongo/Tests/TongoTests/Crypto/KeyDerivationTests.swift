import Testing
import Foundation
import BigInt
@testable import Tongo
import SHE

/// Tests for key derivation functions (ECDH, HKDF, etc.)
/// Reference: TypeScript implementation in tongo-sdk/src/key.ts
struct KeyDerivationTests {

    // MARK: - ECDH Tests

    /// Test ECDH with uncompressed public key
    @Test func testECDHUncompressed() throws {
        // Private key
        let secret = BigInt(12345)

        // Public key (uncompressed format: 0x04 || x || y)
        // This is a valid point on the Stark curve (generator * some scalar)
        let pubKeyHex = "0x04" +
            "01ef15c18599971b7beced415a40f0c7deacfd9b0d1819e03d723d8bc943cfca" +
            "005668060aa49730b7be4801df46ec62de53ecd11abe43a32873000c36e8dc1f"

        // Compute shared secret
        let sharedSecret = try ECDiffieHellman(secret: secret, otherPublicKey: pubKeyHex)

        // Should be 65 bytes (uncompressed)
        #expect(sharedSecret.count == 65)

        // Should start with 0x04
        #expect(sharedSecret[0] == 0x04)
    }

    /// Test ECDH with compressed public key
    @Test func testECDHCompressed() throws {
        // Private key
        let secret = BigInt(67890)

        // Public key (compressed format: 0x02 || x)
        // Using generator x-coordinate with 0x02 prefix
        let pubKeyHex = "0x02" + "01ef15c18599971b7beced415a40f0c7deacfd9b0d1819e03d723d8bc943cfca"

        // Compute shared secret
        let sharedSecret = try ECDiffieHellman(secret: secret, otherPublicKey: pubKeyHex)

        // Should be 65 bytes (uncompressed output)
        #expect(sharedSecret.count == 65)

        // Should start with 0x04
        #expect(sharedSecret[0] == 0x04)
    }

    /// Test ECDH produces same result for both parties
    @Test func testECDHSymmetry() throws {
        // Alice's keys
        let aliceSecret = BigInt(111)
        let alicePublic = starkGenerator.multiply(aliceSecret)

        // Bob's keys
        let bobSecret = BigInt(222)
        let bobPublic = starkGenerator.multiply(bobSecret)

        // Convert public keys to hex (uncompressed)
        let alicePubHex = pointToUncompressedHex(alicePublic)
        let bobPubHex = pointToUncompressedHex(bobPublic)

        // Compute shared secrets
        let aliceShared = try ECDiffieHellman(secret: aliceSecret, otherPublicKey: bobPubHex)
        let bobShared = try ECDiffieHellman(secret: bobSecret, otherPublicKey: alicePubHex)

        // Should be the same
        #expect(aliceShared == bobShared)
    }

    /// Test ECDH with invalid public key
    @Test func testECDHInvalidPublicKey() {
        let secret = BigInt(12345)

        // Invalid prefix
        let invalidHex = "0xFF" + String(repeating: "0", count: 64)

        #expect(throws: TongoError.invalidPublicKey) {
            _ = try ECDiffieHellman(secret: secret, otherPublicKey: invalidHex)
        }
    }

    // MARK: - buildSalt Tests

    /// Test buildSalt function
    @Test func testBuildSalt() throws {
        // Create a mock shared secret (65 bytes: 0x04 + 64 bytes)
        var sharedSecret = Data(count: 65)
        sharedSecret[0] = 0x04
        for i in 1..<65 {
            sharedSecret[i] = UInt8(i % 256)
        }

        let nonce: UInt64 = 12345

        // Build salt
        let salt = try buildSalt(nonce: nonce, sharedSecret: sharedSecret)

        // Should be 32 bytes (SHA-256 output)
        #expect(salt.count == 32)

        // Salt should be deterministic
        let salt2 = try buildSalt(nonce: nonce, sharedSecret: sharedSecret)
        #expect(salt == salt2)

        // Different nonce should give different salt
        let salt3 = try buildSalt(nonce: 67890, sharedSecret: sharedSecret)
        #expect(salt != salt3)
    }

    /// Test buildSalt rejects invalid shared secret
    @Test func testBuildSaltInvalidSharedSecret() {
        // Wrong size
        let wrongSize = Data(count: 32)

        #expect(throws: TongoError.invalidSharedSecret) {
            _ = try buildSalt(nonce: 1, sharedSecret: wrongSize)
        }

        // Wrong prefix
        var wrongPrefix = Data(count: 65)
        wrongPrefix[0] = 0xFF

        #expect(throws: TongoError.invalidSharedSecret) {
            _ = try buildSalt(nonce: 1, sharedSecret: wrongPrefix)
        }
    }

    // MARK: - buildInfo Tests

    /// Test buildInfo function
    @Test func testBuildInfo() throws {
        let contractAddress = "0x1234567890abcdef1234567890abcdef12345678"

        let info = try buildInfo(contractAddress: contractAddress)

        // Should be 64 bytes
        #expect(info.count == 64)

        // First 5 bytes should be "tongo"
        let tongoBytes = Data([116, 111, 110, 103, 111])
        #expect(Data(info.prefix(5)) == tongoBytes)

        // Next 32 bytes should be the contract address (zero-padded)
        let expectedAddress = Data(hex: "0000000000000000000000001234567890abcdef1234567890abcdef12345678")!
        #expect(Data(info[5..<37]) == expectedAddress)

        // Last 27 bytes should be zeros
        let zeros = Data(count: 27)
        #expect(Data(info.suffix(27)) == zeros)
    }

    /// Test buildInfo with full address (32 bytes)
    @Test func testBuildInfoFullAddress() throws {
        let contractAddress = "0x00b4cca30f0f641e01140c1c388f55641f1c3fe5515484e622b6cb91d8cee585"

        let info = try buildInfo(contractAddress: contractAddress)

        #expect(info.count == 64)

        // First 5 bytes should be "tongo"
        let tongoBytes = Data([116, 111, 110, 103, 111])
        #expect(Data(info.prefix(5)) == tongoBytes)
    }

    /// Test buildInfo without 0x prefix
    @Test func testBuildInfoWithoutPrefix() throws {
        let contractAddress = "1234567890abcdef1234567890abcdef12345678"

        let info = try buildInfo(contractAddress: contractAddress)

        #expect(info.count == 64)

        // First 5 bytes should be "tongo"
        let tongoBytes = Data([116, 111, 110, 103, 111])
        #expect(Data(info.prefix(5)) == tongoBytes)
    }

    // MARK: - deriveSymmetricKey Tests

    /// Test full key derivation pipeline
    @Test func testDeriveSymmetricKey() throws {
        // Create ECDH shared secret
        let secret = BigInt(12345)
        let pubKey = starkGenerator.multiply(BigInt(67890))
        let pubKeyHex = pointToUncompressedHex(pubKey)

        let sharedSecret = try ECDiffieHellman(secret: secret, otherPublicKey: pubKeyHex)

        // Derive symmetric key
        let nonce: UInt64 = 1
        let contractAddress = "0x00b4cca30f0f641e01140c1c388f55641f1c3fe5515484e622b6cb91d8cee585"

        let derivedKey = try deriveSymmetricKey(
            secret: sharedSecret,
            nonce: nonce,
            contractAddress: contractAddress
        )

        // Should be 32 bytes (256 bits for XChaCha20)
        #expect(derivedKey.count == 32)

        // Should be deterministic
        let derivedKey2 = try deriveSymmetricKey(
            secret: sharedSecret,
            nonce: nonce,
            contractAddress: contractAddress
        )
        #expect(derivedKey == derivedKey2)

        // Different nonce should give different key
        let derivedKey3 = try deriveSymmetricKey(
            secret: sharedSecret,
            nonce: 2,
            contractAddress: contractAddress
        )
        #expect(derivedKey != derivedKey3)
    }

    /// Test that derived key can be used for encryption
    @Test func testDerivedKeyForEncryption() throws {
        // Derive a key
        let secret = BigInt(111)
        let pubKey = starkGenerator.multiply(BigInt(222))
        let pubKeyHex = pointToUncompressedHex(pubKey)

        let sharedSecret = try ECDiffieHellman(secret: secret, otherPublicKey: pubKeyHex)

        let derivedKey = try deriveSymmetricKey(
            secret: sharedSecret,
            nonce: 1,
            contractAddress: "0x00b4cca30f0f641e01140c1c388f55641f1c3fe5515484e622b6cb91d8cee585"
        )

        // Try to create AEChaCha with the derived key
        let keyBytes = Array(derivedKey)
        let cipher = try AEChaCha(key: keyBytes)

        // Encrypt a balance
        let balance = BigInt(100)
        let aeBalance = try cipher.encryptBalance(balance)

        // Decrypt and verify
        let decrypted = try cipher.decryptBalance(aeBalance)
        #expect(decrypted == balance)
    }

    // MARK: - Helper Functions

    /// Convert ProjectivePoint to uncompressed hex string
    private func pointToUncompressedHex(_ point: ProjectivePoint) -> String {
        let affine = point.toAffine()

        var hex = "04"

        // X coordinate (32 bytes)
        let xHex = String(affine.x, radix: 16)
        hex += xHex.leftPadding(toLength: 64, withPad: "0")

        // Y coordinate (32 bytes)
        let yHex = String(affine.y, radix: 16)
        hex += yHex.leftPadding(toLength: 64, withPad: "0")

        return "0x" + hex
    }
}
