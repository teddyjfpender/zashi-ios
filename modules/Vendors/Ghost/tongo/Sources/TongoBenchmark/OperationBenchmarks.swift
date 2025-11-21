import Foundation
import BigInt
import Tongo
import SHE

struct OperationBenchmarks {

    /// Benchmark field arithmetic operations
    static func runFieldArithmeticBenchmarks() -> BenchmarkSuite {
        print("\n🔢 Running Field Arithmetic Benchmarks...")

        var measurements: [BenchmarkMeasurement] = []

        // Test values of different sizes
        let smallValue = BigInt(12345)
        let mediumValue = BigInt("123456789012345678901234567890")
        let largeValue = BigInt(String(repeating: "9", count: 77), radix: 10)!

        // Field Addition
        measurements.append(
            runBenchmark(name: "fieldAdd", iterations: 100) {
                _ = StarkCurve.fieldAdd(smallValue, mediumValue)
            }
        )

        // Field Multiplication
        measurements.append(
            runBenchmark(name: "fieldMul", iterations: 100) {
                _ = StarkCurve.fieldMul(smallValue, mediumValue)
            }
        )

        // Field Squaring
        measurements.append(
            runBenchmark(name: "fieldSqr", iterations: 100) {
                _ = StarkCurve.fieldSqr(largeValue)
            }
        )

        // Field Inversion (expensive)
        measurements.append(
            runBenchmark(name: "fieldInv", iterations: 20) {
                _ = StarkCurve.fieldInv(mediumValue)
            }
        )

        return BenchmarkSuite(
            name: "Field Arithmetic",
            description: "Low-level field arithmetic operations modulo field prime",
            measurements: measurements
        )
    }

    /// Benchmark elliptic curve point operations
    static func runPointOperationsBenchmarks() -> BenchmarkSuite {
        print("\n📐 Running Point Operations Benchmarks...")

        var measurements: [BenchmarkMeasurement] = []

        let G = GENERATOR
        let H = SECONDARY_GENERATOR
        let scalar = BigInt(123456789)

        // Point Addition
        measurements.append(
            runBenchmark(name: "pointAdd", iterations: 50) {
                _ = G.add(H)
            }
        )

        // Point Doubling
        measurements.append(
            runBenchmark(name: "pointDouble", iterations: 50) {
            _ = G.double()
            }
        )

        // Point Subtraction
        measurements.append(
            runBenchmark(name: "pointSubtract", iterations: 50) {
                _ = G.subtract(H)
            }
        )

        // Scalar Multiplication (small scalar)
        measurements.append(
            runBenchmark(
                name: "scalarMul-small",
                inputSize: 27,  // log2(123456789) ≈ 27 bits
                iterations: 10
            ) {
                _ = G.multiply(scalar)
            }
        )

        // Scalar Multiplication (medium scalar)
        let mediumScalar = BigInt("12345678901234567890")
        measurements.append(
            runBenchmark(
                name: "scalarMul-medium",
                inputSize: 64,
                iterations: 10
            ) {
                _ = G.multiply(mediumScalar)
            }
        )

        // Scalar Multiplication (large scalar)
        let largeScalar = BigInt(String(repeating: "9", count: 77), radix: 10)!
        measurements.append(
            runBenchmark(
                name: "scalarMul-large",
                inputSize: 256,
                iterations: 10
            ) {
                _ = G.multiply(largeScalar)
            }
        )

        // Affine conversion
        measurements.append(
            runBenchmark(name: "toAffine", iterations: 20) {
                _ = G.toAffine()
            }
        )

        return BenchmarkSuite(
            name: "Point Operations",
            description: "Elliptic curve point operations on Stark curve",
            measurements: measurements
        )
    }

    /// Benchmark hashing operations
    static func runHashingBenchmarks() -> BenchmarkSuite {
        print("\n🔐 Running Hashing Benchmarks...")

        var measurements: [BenchmarkMeasurement] = []

        let prefix = BigInt(123456)
        let point = GENERATOR.multiply(BigInt(789))

        // Single commitment challenge
        measurements.append(
            runBenchmark(
                name: "computeChallenge-1",
                inputSize: 1,
                iterations: 50
            ) {
                _ = computeChallenge(prefix: prefix, commitments: [point])
            }
        )

        // Multiple commitments (typical in proofs)
        let commitments = (0..<5).map { GENERATOR.multiply(BigInt($0 + 1)) }
        measurements.append(
            runBenchmark(
                name: "computeChallenge-5",
                inputSize: 5,
                iterations: 50
            ) {
                _ = computeChallenge(prefix: prefix, commitments: commitments)
            }
        )

        // Prefix computation (variable sequence lengths)
        for seqLen in [3, 5, 7, 10] {
            let sequence = (0..<seqLen).map { BigInt($0 + 1) }
            measurements.append(
                runBenchmark(
                    name: "computePrefix",
                    inputSize: seqLen,
                    iterations: 50
                ) {
                    _ = computePrefix(sequence)
                }
            )
        }

        return BenchmarkSuite(
            name: "Hashing Operations",
            description: "Poseidon hash and challenge computation",
            measurements: measurements
        )
    }

    /// Benchmark cipher balance operations
    static func runCipherBalanceBenchmarks() -> BenchmarkSuite {
        print("\n🔒 Running Cipher Balance Benchmarks...")

        var measurements: [BenchmarkMeasurement] = []

        let privateKey = BigInt(290820943832)
        let publicKey = GENERATOR.multiply(privateKey)
        let amounts = [BigInt(100), BigInt(10000), BigInt(1000000)]
        let random = BigInt(89327498324)

        for amount in amounts {
            measurements.append(
                runBenchmark(
                    name: "createCipherBalance",
                    inputSize: Int(String(amount).count),
                    iterations: 10,
                    metadata: ["amount": String(amount)]
                ) {
                    _ = createCipherBalance(y: publicKey, amount: amount, random: random)
                }
            )
        }

        // Decryption
        let cipher = createCipherBalance(y: publicKey, amount: BigInt(500), random: random)
        measurements.append(
            runBenchmark(name: "decryptCipherBalance", iterations: 10) {
                _ = cipher.L.subtract(cipher.R.multiplyUnsafe(privateKey))
            }
        )

        return BenchmarkSuite(
            name: "Cipher Balance Operations",
            description: "ElGamal encryption and decryption",
            measurements: measurements
        )
    }
}
