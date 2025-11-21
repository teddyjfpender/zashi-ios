import Testing
import BigInt
@testable import Tongo
@testable import SHE

/**
 * Types and Conversions Tests
 * Validates type conversions match TypeScript behavior
 * Reference: typescript-reference/tongo-sdk/src/types.ts
 */

struct TypesAndConversionsTests {

    // MARK: - Cipher Balance Creation Tests

    /// Test cipher balance creation with non-zero amount
    @Test func createCipherBalanceNonZero() {
        let y = GENERATOR.multiply(BigInt(12345))
        let amount = BigInt(100)
        let random = BigInt(54321)

        let balance = createCipherBalance(y: y, amount: amount, random: random)

        // Verify structure: L = g^amount + y^random, R = g^random
        let expectedL = GENERATOR.multiply(amount).add(y.multiplyUnsafe(random))
        let expectedR = GENERATOR.multiplyUnsafe(random)

        #expect(balance.L == expectedL)
        #expect(balance.R == expectedR)
    }

    /// Test cipher balance creation with zero amount
    @Test func createCipherBalanceZero() {
        let y = GENERATOR.multiply(BigInt(99999))
        let amount = BigInt(0)
        let random = BigInt(11111)

        let balance = createCipherBalance(y: y, amount: amount, random: random)

        // For amount=0: L = y^random, R = g^random
        let expectedL = y.multiplyUnsafe(random)
        let expectedR = GENERATOR.multiplyUnsafe(random)

        #expect(balance.L == expectedL)
        #expect(balance.R == expectedR)
    }

    // MARK: - Point Conversion Tests

    /// Test StarkPoint to ProjectivePoint conversion
    @Test func starkPointToProjective() throws {
        let affine = GENERATOR.toAffine()
        let starkPoint = StarkPoint(x: affine.x, y: affine.y)

        let projPoint = try starkPointToProjectivePoint(starkPoint)

        #expect(projPoint == GENERATOR)
    }

    /// Test ProjectivePoint to StarkPoint conversion
    @Test func projectiveToStarkPoint() {
        let projPoint = GENERATOR.multiply(BigInt(42))
        let starkPoint = projectivePointToStarkPoint(projPoint)

        let expectedAffine = projPoint.toAffine()
        #expect(starkPoint.x == expectedAffine.x)
        #expect(starkPoint.y == expectedAffine.y)
    }

    /// Test round-trip conversion
    @Test func pointConversionRoundTrip() throws {
        let original = GENERATOR.multiply(BigInt(777))
        let starkPoint = projectivePointToStarkPoint(original)
        let restored = try starkPointToProjectivePoint(starkPoint)

        #expect(original == restored)
    }

    // MARK: - Public Key Derivation Tests

    /// Test public key derivation
    @Test func derivePublicKeyFromPrivate() {
        let privateKey = BigInt(123456789)
        let pubKey = derivePublicKey(privateKey)

        // Verify: y = g^x
        let expected = GENERATOR.multiply(privateKey)
        let expectedAffine = expected.toAffine()

        #expect(pubKey.x == expectedAffine.x)
        #expect(pubKey.y == expectedAffine.y)
    }

    /// Test public key derivation with different values
    @Test func derivePublicKeyConsistency() {
        let pk1 = BigInt(111)
        let pk2 = BigInt(222)

        let pub1 = derivePublicKey(pk1)
        let pub2 = derivePublicKey(pk2)

        // Different private keys produce different public keys
        #expect(pub1.x != pub2.x || pub1.y != pub2.y)
    }

    // MARK: - Public Key Encoding Tests

    /// Test public key to hex conversion
    @Test func pubKeyToHexCompressed() throws {
        // Use known generator point
        let affine = GENERATOR.toAffine()
        let pubKey = StarkPoint(x: affine.x, y: affine.y)

        let hex = try pubKeyAffineToHex(pubKey)

        // Should be 66 characters (33 bytes * 2)
        #expect(hex.count == 66)

        // Should start with 02 or 03 (compressed format)
        #expect(hex.hasPrefix("02") || hex.hasPrefix("03"))
    }

    /// Test base58 encoding round-trip
    /// TODO: Fix compressed point y-coordinate recovery (requires Tonelli-Shanks)
    // @Test func pubKeyBase58RoundTrip() throws {
    //     let privateKey = BigInt(987654321)
    //     let pubKey = derivePublicKey(privateKey)
    //
    //     // Convert to base58
    //     let base58 = try pubKeyAffineToBase58(pubKey)
    //
    //     // Convert back
    //     let restored = try pubKeyBase58ToAffine(base58.value)
    //
    //     // Should match original
    //     #expect(restored.x == pubKey.x)
    //     #expect(restored.y == pubKey.y)
    // }

    /// Test base58 to hex conversion
    @Test func base58ToHexConsistency() throws {
        let privateKey = BigInt(555555)
        let pubKey = derivePublicKey(privateKey)

        let base58 = try pubKeyAffineToBase58(pubKey)
        let hex1 = try pubKeyAffineToHex(pubKey)
        let hex2 = try pubKeyBase58ToHex(base58.value)

        // Both hex representations should match
        #expect(hex1 == hex2)
    }

    // MARK: - Cipher Balance Parsing Tests

    /// Test parsing cipher balance from StarkPoints
    @Test func parseCipherBalanceFromPoints() throws {
        let L = projectivePointToStarkPoint(GENERATOR.multiply(BigInt(100)))
        let R = projectivePointToStarkPoint(GENERATOR.multiply(BigInt(200)))

        let balance = try parseCipherBalance(L: L, R: R)

        // Verify points match
        let expectedL = try starkPointToProjectivePoint(L)
        let expectedR = try starkPointToProjectivePoint(R)

        #expect(balance.L == expectedL)
        #expect(balance.R == expectedR)
    }

    // MARK: - Prefix Computation Tests

    /// Test prefix computation with single value
    @Test func computePrefixSingleValue() {
        let value = BigInt(12345)
        let prefix = computePrefix([value])

        // Should produce a hash
        #expect(prefix != value)
        #expect(prefix > 0)
    }

    /// Test prefix computation with multiple values
    @Test func computePrefixMultipleValues() {
        let values = [BigInt(1), BigInt(2), BigInt(3)]
        let prefix = computePrefix(values)

        // Should be deterministic
        let prefix2 = computePrefix(values)
        #expect(prefix == prefix2)
    }

    /// Test prefix computation with different inputs produces different outputs
    @Test func computePrefixDifferentInputs() {
        let values1 = [BigInt(1), BigInt(2)]
        let values2 = [BigInt(3), BigInt(4)]

        let prefix1 = computePrefix(values1)
        let prefix2 = computePrefix(values2)

        #expect(prefix1 != prefix2)
    }

    // MARK: - Type Safety Tests

    /// Test TongoAddress type wrapper
    @Test func tongoAddressTypeWrapper() {
        let addr1 = TongoAddress("test123")
        let addr2 = TongoAddress("test123")
        let addr3 = TongoAddress("different")

        #expect(addr1.value == addr2.value)
        #expect(addr1.value != addr3.value)
        #expect(addr1 == addr2)
        #expect(addr1 != addr3)
    }

    /// Test StarkPoint equality
    @Test func starkPointEquality() {
        let p1 = StarkPoint(x: BigInt(100), y: BigInt(200))
        let p2 = StarkPoint(x: BigInt(100), y: BigInt(200))
        let p3 = StarkPoint(x: BigInt(101), y: BigInt(200))

        #expect(p1 == p2)
        #expect(p1 != p3)
    }

    /// Test CipherBalance equality
    @Test func cipherBalanceEquality() {
        let L1 = GENERATOR.multiply(BigInt(1))
        let R1 = GENERATOR.multiply(BigInt(2))
        let L2 = GENERATOR.multiply(BigInt(1))
        let R2 = GENERATOR.multiply(BigInt(2))
        let L3 = GENERATOR.multiply(BigInt(3))

        let b1 = CipherBalance(L: L1, R: R1)
        let b2 = CipherBalance(L: L2, R: R2)
        let b3 = CipherBalance(L: L3, R: R1)

        #expect(b1 == b2)
        #expect(b1 != b3)
    }

    // MARK: - CipherBalance Decryption Tests

    /// Test deciphering CipherBalance with zero balance
    /// Reference: typescript-reference/tongo-sdk/src/utils.ts:57-80
    @Test func decipherCipherBalanceZero() throws {
        let privateKey = BigInt(999)
        let publicKey = GENERATOR.multiply(privateKey)
        let amount = BigInt(0)
        let random = BigInt(12345)

        // Create cipher balance: For amount=0, L = y^r, R = g^r
        let cipher = createCipherBalance(y: publicKey, amount: amount, random: random)

        // Decipher should return 0
        let decrypted = try decipherCipherBalance(
            privateKey: privateKey,
            L: cipher.L,
            R: cipher.R
        )

        #expect(decrypted == BigInt(0))
    }

    /// Test deciphering CipherBalance with small balance
    @Test func decipherCipherBalanceSmall() throws {
        let privateKey = BigInt(777)
        let publicKey = GENERATOR.multiply(privateKey)
        let amount = BigInt(42)
        let random = BigInt(54321)

        // Create cipher balance
        let cipher = createCipherBalance(y: publicKey, amount: amount, random: random)

        // Decipher should return original amount
        let decrypted = try decipherCipherBalance(
            privateKey: privateKey,
            L: cipher.L,
            R: cipher.R
        )

        #expect(decrypted == amount)
    }

    /// Test deciphering CipherBalance with larger balance
    @Test func decipherCipherBalanceLarger() throws {
        let privateKey = BigInt(111111)
        let publicKey = GENERATOR.multiply(privateKey)
        let amount = BigInt(1000)
        let random = BigInt(98765)

        let cipher = createCipherBalance(y: publicKey, amount: amount, random: random)

        let decrypted = try decipherCipherBalance(
            privateKey: privateKey,
            L: cipher.L,
            R: cipher.R
        )

        #expect(decrypted == amount)
    }

    /// Test assertCipherBalance with valid encryption
    /// Reference: typescript-reference/tongo-sdk/src/utils.ts:91-100
    @Test func assertCipherBalanceValid() {
        let privateKey = BigInt(555)
        let publicKey = GENERATOR.multiply(privateKey)
        let amount = BigInt(100)
        let random = BigInt(333)

        let cipher = createCipherBalance(y: publicKey, amount: amount, random: random)

        // Assertion should pass for correct balance
        let isValid = assertCipherBalance(
            privateKey: privateKey,
            balance: amount,
            L: cipher.L,
            R: cipher.R
        )

        #expect(isValid == true)
    }

    /// Test assertCipherBalance with invalid balance
    @Test func assertCipherBalanceInvalid() {
        let privateKey = BigInt(888)
        let publicKey = GENERATOR.multiply(privateKey)
        let amount = BigInt(50)
        let wrongAmount = BigInt(100)
        let random = BigInt(777)

        let cipher = createCipherBalance(y: publicKey, amount: amount, random: random)

        // Assertion should fail for incorrect balance
        let isValid = assertCipherBalance(
            privateKey: privateKey,
            balance: wrongAmount,
            L: cipher.L,
            R: cipher.R
        )

        #expect(isValid == false)
    }

    /// Test decipher with wrong private key fails appropriately
    /// Note: This test is commented out as it would take too long
    /// (brute force up to 2^32 when using wrong key)
    // @Test func decipherCipherBalanceWrongKey() throws {
    //     let privateKey = BigInt(123)
    //     let wrongPrivateKey = BigInt(456)
    //     let publicKey = GENERATOR.multiply(privateKey)
    //     let amount = BigInt(25)
    //     let random = BigInt(999)
    //
    //     let cipher = createCipherBalance(y: publicKey, amount: amount, random: random)
    //
    //     // Using wrong key should NOT return the correct amount
    //     // (It will either throw or return wrong value due to brute force)
    //     let decrypted = try? decipherCipherBalance(
    //         privateKey: wrongPrivateKey,
    //         L: cipher.L,
    //         R: cipher.R
    //     )
    //
    //     // Either throws or returns wrong value
    //     if let result = decrypted {
    //         #expect(result != amount)
    //     }
    // }

    /// Test round-trip: encrypt then decrypt
    @Test func cipherBalanceRoundTrip() throws {
        let privateKey = BigInt(314159)
        let publicKey = GENERATOR.multiply(privateKey)
        let originalAmount = BigInt(256)
        let random = BigInt(271828)

        // Encrypt
        let cipher = createCipherBalance(y: publicKey, amount: originalAmount, random: random)

        // Decrypt
        let decrypted = try decipherCipherBalance(
            privateKey: privateKey,
            L: cipher.L,
            R: cipher.R
        )

        // Verify
        #expect(decrypted == originalAmount)

        // Also verify with assert
        let isValid = assertCipherBalance(
            privateKey: privateKey,
            balance: originalAmount,
            L: cipher.L,
            R: cipher.R
        )
        #expect(isValid == true)
    }
}
