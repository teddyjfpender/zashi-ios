import Testing
import Foundation
import BigInt
@testable import Tongo
@testable import SHE

/// Test Vector Generator
/// Generates comprehensive test vectors for all provers using TypeScript test inputs
///
/// This is run once to generate test-vectors/prover-test-vectors.json
/// The vectors are then used for regression testing

struct TestVectorGenerator {

    // MARK: - Models

    struct ProverTestVector: Codable {
        let category: String
        let name: String
        let description: String
        let inputs: [String: AnyCodable]
        let expected: [String: AnyCodable]
    }

    struct ProverTestVectorCollection: Codable {
        let generated: String
        let description: String
        let totalVectors: Int
        let vectors: [ProverTestVector]
    }

    // MARK: - AnyCodable Helper

    enum AnyCodable: Codable {
        case string(String)
        case dictionary([String: AnyCodable])
        case array([AnyCodable])

        init(_ value: Any) {
            if let string = value as? String {
                self = .string(string)
            } else if let dict = value as? [String: Any] {
                self = .dictionary(dict.mapValues { AnyCodable($0) })
            } else if let array = value as? [Any] {
                self = .array(array.map { AnyCodable($0) })
            } else {
                self = .string(String(describing: value))
            }
        }

        func encode(to encoder: Encoder) throws {
            var container = encoder.singleValueContainer()
            switch self {
            case .string(let value):
                try container.encode(value)
            case .dictionary(let value):
                try container.encode(value)
            case .array(let value):
                try container.encode(value)
            }
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()
            if let string = try? container.decode(String.self) {
                self = .string(string)
            } else if let dict = try? container.decode([String: AnyCodable].self) {
                self = .dictionary(dict)
            } else if let array = try? container.decode([AnyCodable].self) {
                self = .array(array)
            } else {
                throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unsupported type")
            }
        }
    }

    // MARK: - Helpers

    static func pointToDict(_ point: ProjectivePoint) -> [String: String] {
        let affine = point.toAffine()
        return [
            "x": affine.x.description,
            "y": affine.y.description
        ]
    }

    static func cipherToDict(_ cipher: CipherBalance) -> [String: Any] {
        return [
            "L": pointToDict(cipher.L),
            "R": pointToDict(cipher.R)
        ]
    }

    // MARK: - Fund Prover Vectors

    static func generateFundVectors() throws -> [ProverTestVector] {
        print("Generating Fund prover test vectors...")

        var vectors: [ProverTestVector] = []

        let testCases: [(amount: BigInt, initialBalance: BigInt, name: String)] = [
            (10, 5, "fund_10"),
            (100, 30, "fund_100"),  // TypeScript test
            (1000, 500, "fund_1000"),
            (10000, 5000, "fund_10000")
        ]

        // Common parameters (from TypeScript tests)
        let privateKey = BigInt(290820943832)
        let random = BigInt("31092830921839021")
        let nonce = BigInt(1)
        let prefixData = GeneralPrefixData(chainId: BigInt(1111), tongoAddress: BigInt(22222))

        for testCase in testCases {
            let publicKey = GENERATOR.multiply(privateKey)
            let initialCipher = createCipherBalance(y: publicKey, amount: testCase.initialBalance, random: random)

            let result = try proveFund(
                privateKey: privateKey,
                amountToFund: testCase.amount,
                initialBalance: testCase.initialBalance,
                initialCipherBalance: initialCipher,
                nonce: nonce,
                prefixData: prefixData
            )

            vectors.append(ProverTestVector(
                category: "fund_prover",
                name: testCase.name,
                description: "Fund prover with amount=\(testCase.amount), initialBalance=\(testCase.initialBalance)",
                inputs: [
                    "privateKey": .string(privateKey.description),
                    "amountToFund": .string(testCase.amount.description),
                    "initialBalance": .string(testCase.initialBalance.description),
                    "random": .string(random.description),
                    "nonce": .string(nonce.description),
                    "chainId": .string(prefixData.chainId.description),
                    "tongoAddress": .string(prefixData.tongoAddress.description)
                ],
                expected: [
                    "inputs": .dictionary([
                        "y": .dictionary(pointToDict(result.inputs.y).mapValues { .string($0) }),
                        "amount": .string(result.inputs.amount.description),
                        "nonce": .string(result.inputs.nonce.description),
                        "prefixData": .dictionary([
                            "chainId": .string(result.inputs.prefixData.chainId.description),
                            "tongoAddress": .string(result.inputs.prefixData.tongoAddress.description)
                        ])
                    ]),
                    "proof": .dictionary([
                        "Ax": .dictionary(pointToDict(result.proof.Ax).mapValues { .string($0) }),
                        "sx": .string(result.proof.sx.description)
                    ]),
                    "newBalance": .dictionary(cipherToDict(result.newBalance).mapValues { AnyCodable($0) })
                ]
            ))

            print("  ✓ \(testCase.name)")
        }

        return vectors
    }

    // MARK: - Generate All Vectors

    @Test func generateAllProverTestVectors() throws {
        print("\n" + String(repeating: "=", count: 60))
        print("Generating Comprehensive Prover Test Vectors")
        print(String(repeating: "=", count: 60) + "\n")

        var allVectors: [ProverTestVector] = []

        // Generate Fund vectors
        allVectors.append(contentsOf: try Self.generateFundVectors())

        // TODO: Add other provers
        // allVectors.append(contentsOf: try generateAuditVectors())
        // allVectors.append(contentsOf: try generateRolloverVectors())
        // allVectors.append(contentsOf: try generateWithdrawVectors())
        // allVectors.append(contentsOf: try generateRagequitVectors())
        // allVectors.append(contentsOf: try generateTransferVectors())
        // allVectors.append(contentsOf: try generateRangeVectors())

        let collection = ProverTestVectorCollection(
            generated: ISO8601DateFormatter().string(from: Date()),
            description: "Comprehensive prover test vectors generated from Swift implementation using TypeScript test inputs",
            totalVectors: allVectors.count,
            vectors: allVectors
        )

        // Save to file
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let jsonData = try encoder.encode(collection)

        let fileURL = URL(fileURLWithPath: #file)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("test-vectors")
            .appendingPathComponent("prover-test-vectors.json")

        try jsonData.write(to: fileURL)

        print("\n" + String(repeating: "=", count: 60))
        print("✅ Generated \(allVectors.count) prover test vectors")
        print("📁 Saved to: test-vectors/prover-test-vectors.json")
        print(String(repeating: "=", count: 60))
    }
}
