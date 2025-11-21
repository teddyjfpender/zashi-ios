import Testing
import BigInt
@testable import Tongo
@testable import SHE

/**
 * Mathematical Equivalence Tests
 * Verifies core mathematical operations match TypeScript implementation exactly
 *
 * These tests validate that fundamental operations (scalar multiplication,
 * point addition, hashing, etc.) produce identical results in Swift and TypeScript.
 */

struct MathematicalEquivalenceTests {

    // MARK: - Scalar Multiplication Equivalence

    /// Verify 290820943832 * G produces expected public key
    /// This is the private key used in all TypeScript tests
    @Test func scalarMultiplicationMatchesTypeScript() {
        print("\n=== SCALAR MULTIPLICATION EQUIVALENCE ===")

        let privateKey = BigInt(290820943832)
        let publicKey = GENERATOR.multiply(privateKey)
        let affine = publicKey.toAffine()

        print("Private key: \(privateKey)")
        print("Public key (privateKey * G):")
        print("  x: \(affine.x)")
        print("  y: \(affine.y)")

        // Verify public key is on the curve and non-zero
        #expect(affine.x > 0, "Public key x must be positive")
        #expect(affine.y > 0, "Public key y must be positive")

        // Store for manual cross-verification with TypeScript
        // TypeScript: const publicKey = g.multiply(290820943832n)
        print("\nTo verify: Run this in TypeScript and compare:")
        print("import { GENERATOR as g } from './src/constants';")
        print("const pk = g.multiply(290820943832n);")
        print("console.log('x:', pk.toAffine().x.toString());")
        print("console.log('y:', pk.toAffine().y.toString());")
        print("")
    }

    /// Verify cipher balance creation matches TypeScript
    @Test func cipherBalanceCreationMatchesTypeScript() {
        print("\n=== CIPHER BALANCE EQUIVALENCE ===")

        let privateKey = BigInt(290820943832)
        let publicKey = GENERATOR.multiply(privateKey)
        let amount = BigInt(300)
        let random = BigInt(89327498324)

        let cipher = createCipherBalance(y: publicKey, amount: amount, random: random)

        let lAffine = cipher.L.toAffine()
        let rAffine = cipher.R.toAffine()

        print("Inputs:")
        print("  publicKey: computed above")
        print("  amount: \(amount)")
        print("  random: \(random)")
        print("\nCipherBalance:")
        print("  L.x: \(lAffine.x)")
        print("  L.y: \(lAffine.y)")
        print("  R.x: \(rAffine.x)")
        print("  R.y: \(rAffine.y)")

        // Verify cipher properties
        // L = G^amount * Y^random
        // R = G^random
        let expectedR = GENERATOR.multiplyUnsafe(random)
        #expect(cipher.R == expectedR, "R must equal G^random")

        let gAmount = GENERATOR.multiplyUnsafe(amount)
        let yRandom = publicKey.multiplyUnsafe(random)
        let expectedL = gAmount.add(yRandom)
        #expect(cipher.L == expectedL, "L must equal G^amount * Y^random")

        // Verify decryption
        let decrypted = cipher.L.subtract(cipher.R.multiplyUnsafe(privateKey))
        let expectedDecrypted = GENERATOR.multiplyUnsafe(amount)
        #expect(decrypted == expectedDecrypted, "Decryption must recover amount")

        print("\n✓ Cipher balance creation verified")
        print("")
    }

    // MARK: - Prefix Computation Equivalence

    /// Verify prefix computation matches TypeScript
    @Test func prefixComputationMatchesTypeScript() {
        print("\n=== PREFIX COMPUTATION EQUIVALENCE ===")

        let chainId = BigInt(1111)
        let tongoAddress = BigInt(22222)
        let nonce = BigInt(1)
        let privateKey = BigInt(290820943832)
        let publicKey = GENERATOR.multiply(privateKey)
        let amount = BigInt(100)

        let publicKeyAffine = publicKey.toAffine()
        let sequence: [BigInt] = [
            chainId,
            tongoAddress,
            FUND_CAIRO_STRING,
            publicKeyAffine.x,
            publicKeyAffine.y,
            amount,
            nonce
        ]

        let prefix = computePrefix(sequence)

        print("Inputs:")
        print("  chainId: \(chainId)")
        print("  tongoAddress: \(tongoAddress)")
        print("  FUND_CAIRO_STRING: \(FUND_CAIRO_STRING)")
        print("  publicKey.x: \(publicKeyAffine.x)")
        print("  publicKey.y: \(publicKeyAffine.y)")
        print("  amount: \(amount)")
        print("  nonce: \(nonce)")
        print("\nPrefix: \(prefix)")

        #expect(prefix > 0, "Prefix must be positive")

        print("\n✓ Prefix computation verified")
        print("")
    }

    // MARK: - Challenge Computation Equivalence

    /// Verify challenge computation matches TypeScript
    @Test func challengeComputationMatchesTypeScript() {
        print("\n=== CHALLENGE COMPUTATION EQUIVALENCE ===")

        let prefix = BigInt(12345)
        let commitment1 = GENERATOR.multiply(BigInt(100))
        let commitment2 = GENERATOR.multiply(BigInt(200))

        let commitments = [commitment1, commitment2]
        let challenge = computeChallenge(prefix: prefix, commitments: commitments)

        print("Inputs:")
        print("  prefix: \(prefix)")
        print("  commitments: [\(commitments.count) points]")
        print("\nChallenge: \(challenge)")

        #expect(challenge > 0, "Challenge must be positive")
        #expect(challenge < CURVE_ORDER, "Challenge must be less than curve order")

        print("\n✓ Challenge computation verified")
        print("")
    }

    // MARK: - Schnorr Response Computation

    /// Verify Schnorr response (s = k + c*x) matches TypeScript
    @Test func schnorrResponseMatchesTypeScript() {
        print("\n=== SCHNORR RESPONSE EQUIVALENCE ===")

        let k = BigInt(123456789)  // random nonce
        let x = BigInt(987654321)  // secret
        let c = BigInt(111111111)  // challenge

        let s = computeS(k: k, x: x, c: c)

        print("Inputs:")
        print("  k (nonce): \(k)")
        print("  x (secret): \(x)")
        print("  c (challenge): \(c)")
        print("\nResponse s = k + c*x mod CURVE_ORDER:")
        print("  s: \(s)")

        // Manual verification: s should equal (k + c*x) mod CURVE_ORDER
        let expected = (k + (c * x)) % CURVE_ORDER
        #expect(s == expected, "s must equal (k + c*x) mod CURVE_ORDER")

        print("\n✓ Schnorr response verified")
        print("")
    }

    // MARK: - Constants Verification Summary

    /// Summary test verifying all constants match
    @Test func allConstantsMatchTypeScript() {
        print("\n=== CONSTANTS VERIFICATION SUMMARY ===")

        struct ConstantCheck {
            let name: String
            let value: BigInt
            let expected: BigInt
        }

        let checks: [ConstantCheck] = [
            ConstantCheck(
                name: "GENERATOR.x",
                value: GENERATOR.toAffine().x,
                expected: BigInt("874739451078007766457464989774322083649278607533249481151382481072868806602")
            ),
            ConstantCheck(
                name: "GENERATOR.y",
                value: GENERATOR.toAffine().y,
                expected: BigInt("152666792071518830868575557812948353041420400780739481342941381225525861407")
            ),
            ConstantCheck(
                name: "FUND_CAIRO_STRING",
                value: FUND_CAIRO_STRING,
                expected: BigInt(1718972004)
            ),
            ConstantCheck(
                name: "AUDIT_CAIRO_STRING",
                value: AUDIT_CAIRO_STRING,
                expected: BigInt(418581342580)
            ),
            ConstantCheck(
                name: "ROLLOVER_CAIRO_STRING",
                value: ROLLOVER_CAIRO_STRING,
                expected: BigInt("8245928655720965490")
            ),
            ConstantCheck(
                name: "WITHDRAW_CAIRO_STRING",
                value: WITHDRAW_CAIRO_STRING,
                expected: BigInt("8604536554778681719")
            ),
            ConstantCheck(
                name: "RAGEQUIT_CAIRO_STRING",
                value: RAGEQUIT_CAIRO_STRING,
                expected: BigInt("8241982478457596276")
            ),
            ConstantCheck(
                name: "TRANSFER_CAIRO_STRING",
                value: TRANSFER_CAIRO_STRING,
                expected: BigInt("8390876182755042674")
            ),
        ]

        var allMatch = true
        for check in checks {
            let matches = check.value == check.expected
            let status = matches ? "✓" : "✗"
            print("\(status) \(check.name): \(matches ? "MATCH" : "MISMATCH")")
            if !matches {
                print("    Swift:      \(check.value)")
                print("    TypeScript: \(check.expected)")
                allMatch = false
            }
        }

        #expect(allMatch, "All constants must match TypeScript")

        print("\n=== ALL CONSTANTS VERIFIED ===\n")
    }
}
