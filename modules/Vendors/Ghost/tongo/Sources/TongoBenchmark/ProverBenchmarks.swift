import Foundation
import BigInt
import Tongo
import SHE

struct ProverBenchmarks {

    /// Common test data
    private static let privateKey = BigInt(290820943832)
    private static let auditorPrivateKey = BigInt(109283109831)
    private static let receiverPrivateKey = BigInt(91283091283109)
    private static let chainId = BigInt(1111)
    private static let tongoAddress = BigInt(22222)
    private static let nonce = BigInt(1)

    /// Benchmark Range Proof generation across different bit sizes
    static func runRangeProofBenchmarks() -> BenchmarkSuite {
        print("\n📏 Running Range Proof Benchmarks...")

        var measurements: [BenchmarkMeasurement] = []

        // Test range proofs for different bit sizes: 4, 8, 12, 16, 20, 24, 28, 32
        let bitSizes = [4, 8, 12, 16, 20, 24, 28, 32]

        for bitSize in bitSizes {
            let maxValue = (BigInt(1) << bitSize) - 1
            let amount = maxValue / 2  // Use middle of range

            measurements.append(
                runBenchmark(
                    name: "rangeProof",
                    inputSize: bitSize,
                    iterations: bitSize <= 16 ? 10 : 5,  // Fewer iterations for large proofs
                    metadata: ["bitSize": String(bitSize), "amount": String(amount)]
                ) {
                    _ = try! generateRangeProof(
                        amount: amount,
                        bitSize: bitSize,
                        initialPrefix: BigInt(12345)
                    )
                }
            )
        }

        return BenchmarkSuite(
            name: "Range Proof",
            description: "Range proof generation across different bit sizes (4-32 bits)",
            measurements: measurements
        )
    }

    /// Benchmark Fund prover
    static func runFundProverBenchmarks() -> BenchmarkSuite {
        print("\n💰 Running Fund Prover Benchmarks...")

        var measurements: [BenchmarkMeasurement] = []

        let publicKey = GENERATOR.multiply(privateKey)
        let prefixData = GeneralPrefixData(chainId: chainId, tongoAddress: tongoAddress)

        // Different amounts to fund
        let amounts: [BigInt] = [10, 100, 1000, 10000, 100000, 1000000]

        for amount in amounts {
            let initialBalance = BigInt(50)
            let random = BigInt(31092830921839021)
            let initialCipher = createCipherBalance(y: publicKey, amount: initialBalance, random: random)

            measurements.append(
                runBenchmark(
                    name: "proveFund",
                    inputSize: Int(String(amount).count),
                    iterations: 10,
                    metadata: ["amount": String(amount)]
                ) {
                    _ = try! proveFund(
                        privateKey: privateKey,
                        amountToFund: amount,
                        initialBalance: initialBalance,
                        initialCipherBalance: initialCipher,
                        nonce: nonce,
                        prefixData: prefixData
                    )
                }
            )
        }

        return BenchmarkSuite(
            name: "Fund Prover",
            description: "Fund operation proof generation with varying amounts",
            measurements: measurements
        )
    }

    /// Benchmark Audit prover
    static func runAuditProverBenchmarks() -> BenchmarkSuite {
        print("\n🔍 Running Audit Prover Benchmarks...")

        var measurements: [BenchmarkMeasurement] = []

        let publicKey = GENERATOR.multiply(privateKey)
        let auditorPublicKey = GENERATOR.multiply(auditorPrivateKey)

        // Different balance sizes
        let balances: [BigInt] = [100, 1000, 10000, 100000, 1000000]

        for balance in balances {
            let random = BigInt(89327498324)
            let initialCipher = createCipherBalance(y: publicKey, amount: balance, random: random)

            measurements.append(
                runBenchmark(
                    name: "proveAudit",
                    inputSize: Int(String(balance).count),
                    iterations: 10,
                    metadata: ["balance": String(balance)]
                ) {
                    _ = try! proveAudit(
                        privateKey: privateKey,
                        initialBalance: balance,
                        initialCipherBalance: initialCipher,
                        auditorPubKey: auditorPublicKey
                    )
                }
            )
        }

        return BenchmarkSuite(
            name: "Audit Prover",
            description: "Audit operation proof generation with varying balances",
            measurements: measurements
        )
    }

    /// Benchmark Rollover prover
    static func runRolloverProverBenchmarks() -> BenchmarkSuite {
        print("\n🔄 Running Rollover Prover Benchmarks...")

        var measurements: [BenchmarkMeasurement] = []

        let prefixData = GeneralPrefixData(chainId: chainId, tongoAddress: tongoAddress)

        // Rollover doesn't vary much by input, but test consistency
        measurements.append(
            runBenchmark(name: "proveRollover", iterations: 20) {
                _ = try! proveRollover(
                    privateKey: privateKey,
                    nonce: nonce,
                    prefixData: prefixData
                )
            }
        )

        return BenchmarkSuite(
            name: "Rollover Prover",
            description: "Rollover operation proof generation",
            measurements: measurements
        )
    }

    /// Benchmark Withdraw prover across different bit sizes
    static func runWithdrawProverBenchmarks() -> BenchmarkSuite {
        print("\n💸 Running Withdraw Prover Benchmarks...")

        var measurements: [BenchmarkMeasurement] = []

        let publicKey = GENERATOR.multiply(privateKey)
        let prefixData = GeneralPrefixData(chainId: chainId, tongoAddress: tongoAddress)
        let to = BigInt(92038923)

        // Test different bit sizes for range proofs
        let bitSizes = [8, 16, 24, 32]

        for bitSize in bitSizes {
            let maxAmount = (BigInt(1) << bitSize) - 1
            let initialBalance = maxAmount
            let withdrawAmount = maxAmount / 2

            let random = BigInt(89327498324)
            let initialCipher = createCipherBalance(y: publicKey, amount: initialBalance, random: random)

            measurements.append(
                runBenchmark(
                    name: "proveWithdraw",
                    inputSize: bitSize,
                    iterations: bitSize <= 16 ? 10 : 3,
                    metadata: ["bitSize": String(bitSize), "withdrawAmount": String(withdrawAmount)]
                ) {
                    _ = try! proveWithdraw(
                        privateKey: privateKey,
                        initialBalance: initialBalance,
                        amount: withdrawAmount,
                        to: to,
                        initialCipherBalance: initialCipher,
                        nonce: nonce,
                        bitSize: bitSize,
                        prefixData: prefixData
                    )
                }
            )
        }

        return BenchmarkSuite(
            name: "Withdraw Prover",
            description: "Withdraw operation proof generation across different range proof bit sizes",
            measurements: measurements
        )
    }

    /// Benchmark Ragequit prover
    static func runRagequitProverBenchmarks() -> BenchmarkSuite {
        print("\n😤 Running Ragequit Prover Benchmarks...")

        var measurements: [BenchmarkMeasurement] = []

        let publicKey = GENERATOR.multiply(privateKey)
        let prefixData = GeneralPrefixData(chainId: chainId, tongoAddress: tongoAddress)
        let to = BigInt(92038923)

        // Different full amounts
        let amounts: [BigInt] = [100, 1000, 10000, 100000]

        for amount in amounts {
            let random = BigInt(89327498324)
            let initialCipher = createCipherBalance(y: publicKey, amount: amount, random: random)

            measurements.append(
                runBenchmark(
                    name: "proveRagequit",
                    inputSize: Int(String(amount).count),
                    iterations: 10,
                    metadata: ["amount": String(amount)]
                ) {
                    _ = try! proveRagequit(
                        privateKey: privateKey,
                        initialCipherBalance: initialCipher,
                        nonce: nonce,
                        to: to,
                        fullAmount: amount,
                        prefixData: prefixData
                    )
                }
            )
        }

        return BenchmarkSuite(
            name: "Ragequit Prover",
            description: "Ragequit operation proof generation with varying amounts",
            measurements: measurements
        )
    }

    /// Benchmark Transfer prover across different bit sizes
    static func runTransferProverBenchmarks() -> BenchmarkSuite {
        print("\n🔀 Running Transfer Prover Benchmarks...")

        var measurements: [BenchmarkMeasurement] = []

        let senderPublicKey = GENERATOR.multiply(privateKey)
        let receiverPublicKey = GENERATOR.multiply(receiverPrivateKey)
        let prefixData = GeneralPrefixData(chainId: chainId, tongoAddress: tongoAddress)

        // Test different bit sizes (transfer uses 2 range proofs)
        let bitSizes = [8, 16, 24, 32]

        for bitSize in bitSizes {
            let maxAmount = (BigInt(1) << bitSize) - 1
            let initialBalance = maxAmount
            let transferAmount = maxAmount / 2

            let random = BigInt(7432847328432)
            let initialCipher = createCipherBalance(y: senderPublicKey, amount: initialBalance, random: random)

            measurements.append(
                runBenchmark(
                    name: "proveTransfer",
                    inputSize: bitSize,
                    iterations: bitSize <= 16 ? 8 : 2,  // Very expensive for 32-bit
                    metadata: ["bitSize": String(bitSize), "transferAmount": String(transferAmount)]
                ) {
                    _ = try! proveTransfer(
                        privateKey: privateKey,
                        to: receiverPublicKey,
                        initialBalance: initialBalance,
                        amountToTransfer: transferAmount,
                        initialCipherBalance: initialCipher,
                        nonce: nonce,
                        bitSize: bitSize,
                        prefixData: prefixData
                    )
                }
            )
        }

        return BenchmarkSuite(
            name: "Transfer Prover",
            description: "Transfer operation proof generation across different range proof bit sizes (uses 2 range proofs)",
            measurements: measurements
        )
    }
}
