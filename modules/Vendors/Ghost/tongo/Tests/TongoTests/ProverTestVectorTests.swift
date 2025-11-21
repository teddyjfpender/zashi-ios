import Testing
import Foundation
import BigInt
@testable import Tongo
@testable import SHE

/// Prover test vectors generated from TypeScript implementation
/// Location: test-vectors/prover-test-vectors.json
struct ProverTestVectorTests {

    // MARK: - Test Vector Models

    struct TestVectorCollection: Codable {
        let generated: String
        let description: String
        let totalVectors: Int
        let vectors: [TestVector]
    }

    struct TestVector: Codable {
        let category: String
        let name: String
        let description: String
        let inputs: [String: AnyCodable]
        let expected: [String: AnyCodable]
    }

    struct AnyCodable: Codable {
        let value: Any

        init(_ value: Any) {
            self.value = value
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()

            if let string = try? container.decode(String.self) {
                value = string
            } else if let int = try? container.decode(Int.self) {
                value = int
            } else if let dict = try? container.decode([String: AnyCodable].self) {
                value = dict
            } else if let array = try? container.decode([AnyCodable].self) {
                value = array
            } else {
                throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unsupported type")
            }
        }

        func encode(to encoder: Encoder) throws {
            var container = encoder.singleValueContainer()

            if let string = value as? String {
                try container.encode(string)
            } else if let int = value as? Int {
                try container.encode(int)
            } else if let dict = value as? [String: AnyCodable] {
                try container.encode(dict)
            } else if let array = value as? [AnyCodable] {
                try container.encode(array)
            }
        }

        var stringValue: String? {
            return value as? String
        }

        var dictValue: [String: AnyCodable]? {
            return value as? [String: AnyCodable]
        }

        subscript(key: String) -> AnyCodable? {
            return dictValue?[key]
        }
    }

    // MARK: - Helper Functions

    func loadTestVectors() throws -> TestVectorCollection {
        let fileURL = URL(fileURLWithPath: #file)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("test-vectors")
            .appendingPathComponent("prover-test-vectors.json")

        let data = try Data(contentsOf: fileURL)
        let decoder = JSONDecoder()
        return try decoder.decode(TestVectorCollection.self, from: data)
    }

    func parsePoint(_ point: AnyCodable) -> ProjectivePoint {
        guard let x = point["x"]?.stringValue,
              let y = point["y"]?.stringValue else {
            fatalError("Invalid point structure")
        }

        return ProjectivePoint(
            x: BigInt(x, radix: 10)!,
            y: BigInt(y, radix: 10)!,
            z: BigInt(1)
        )
    }

    func parseCipherBalance(_ cipher: AnyCodable) -> CipherBalance {
        guard let L = cipher["L"],
              let R = cipher["R"] else {
            fatalError("Invalid cipher balance structure")
        }

        return CipherBalance(
            L: parsePoint(L),
            R: parsePoint(R)
        )
    }

    // MARK: - Fund Prover Tests

    @Test func testFundProverVectors() throws {
        let collection = try loadTestVectors()
        let fundVectors = collection.vectors.filter { $0.category == "fund_prover" }

        print("\n📦 Testing \(fundVectors.count) Fund prover vectors from TypeScript")

        for vector in fundVectors {
            print("  Testing: \(vector.name)")

            // Parse inputs
            guard let privateKeyStr = vector.inputs["privateKey"]?.stringValue,
                  let amountStr = vector.inputs["amountToFund"]?.stringValue,
                  let initialBalanceStr = vector.inputs["initialBalance"]?.stringValue,
                  let randomStr = vector.inputs["random"]?.stringValue,
                  let nonceStr = vector.inputs["nonce"]?.stringValue,
                  let chainIdStr = vector.inputs["chainId"]?.stringValue,
                  let tongoAddressStr = vector.inputs["tongoAddress"]?.stringValue,
                  let privateKey = BigInt(privateKeyStr, radix: 10),
                  let amount = BigInt(amountStr, radix: 10),
                  let initialBalance = BigInt(initialBalanceStr, radix: 10),
                  let random = BigInt(randomStr, radix: 10),
                  let nonce = BigInt(nonceStr, radix: 10),
                  let chainId = BigInt(chainIdStr, radix: 10),
                  let tongoAddress = BigInt(tongoAddressStr, radix: 10) else {
                Issue.record("Failed to parse inputs for \(vector.name)")
                continue
            }

            // Create initial cipher balance
            let publicKey = GENERATOR.multiply(privateKey)
            let initialCipher = createCipherBalance(y: publicKey, amount: initialBalance, random: random)

            // Parse expected outputs from TypeScript
            guard let expectedInputs = vector.expected["inputs"],
                  let expectedProof = vector.expected["proof"],
                  let expectedNewBalance = vector.expected["newBalance"] else {
                Issue.record("Failed to parse expected outputs for \(vector.name)")
                continue
            }

            // Parse TypeScript-generated values
            guard let tsYDict = expectedInputs["y"],
                  let tsAmountStr = expectedInputs["amount"]?.stringValue,
                  let tsNonceStr = expectedInputs["nonce"]?.stringValue,
                  let tsAxDict = expectedProof["Ax"],
                  let tsSxStr = expectedProof["sx"]?.stringValue,
                  let tsAmount = BigInt(tsAmountStr, radix: 10),
                  let tsNonce = BigInt(tsNonceStr, radix: 10),
                  let tsSx = BigInt(tsSxStr, radix: 10) else {
                Issue.record("Failed to parse TypeScript values for \(vector.name)")
                continue
            }

            let tsY = parsePoint(tsYDict)
            let tsAx = parsePoint(tsAxDict)
            let tsNewBalance = parseCipherBalance(expectedNewBalance)

            // Validate TypeScript proof using Swift verifier
            let tsInputs = InputsFund(
                y: tsY,
                amount: tsAmount,
                nonce: tsNonce,
                prefixData: GeneralPrefixData(chainId: chainId, tongoAddress: tongoAddress)
            )
            let tsProof = ProofOfFund(Ax: tsAx, sx: tsSx)

            // Verify TypeScript-generated proof is valid
            try verifyFund(inputs: tsInputs, proof: tsProof)

            // Validate that Swift generates a valid proof too (may be different due to randomness)
            let swiftResult = try proveFund(
                privateKey: privateKey,
                amountToFund: amount,
                initialBalance: initialBalance,
                initialCipherBalance: initialCipher,
                nonce: nonce,
                prefixData: GeneralPrefixData(chainId: chainId, tongoAddress: tongoAddress)
            )

            // Verify Swift-generated proof is valid
            try verifyFund(inputs: swiftResult.inputs, proof: swiftResult.proof)

            // Validate both produce the same newBalance (deterministic based on inputs)
            #expect(swiftResult.newBalance.L == tsNewBalance.L, "NewBalance.L mismatch for \(vector.name)")
            #expect(swiftResult.newBalance.R == tsNewBalance.R, "NewBalance.R mismatch for \(vector.name)")

            print("    ✓ \(vector.name): TypeScript proof verified, Swift proof verified, outputs match")
        }

        print("\n✅ All \(fundVectors.count) Fund prover vectors validated successfully\n")
    }

    // MARK: - Rollover Prover Tests

    @Test func testRolloverProverVectors() throws {
        let collection = try loadTestVectors()
        let rolloverVectors = collection.vectors.filter { $0.category == "rollover_prover" }

        print("\n📦 Testing \(rolloverVectors.count) Rollover prover vectors from TypeScript")

        for vector in rolloverVectors {
            print("  Testing: \(vector.name)")

            // Parse inputs
            guard let privateKeyStr = vector.inputs["privateKey"]?.stringValue,
                  let nonceStr = vector.inputs["nonce"]?.stringValue,
                  let chainIdStr = vector.inputs["chainId"]?.stringValue,
                  let tongoAddressStr = vector.inputs["tongoAddress"]?.stringValue,
                  let privateKey = BigInt(privateKeyStr, radix: 10),
                  let nonce = BigInt(nonceStr, radix: 10),
                  let chainId = BigInt(chainIdStr, radix: 10),
                  let tongoAddress = BigInt(tongoAddressStr, radix: 10) else {
                Issue.record("Failed to parse inputs for \(vector.name)")
                continue
            }

            // Parse expected outputs from TypeScript
            guard let expectedInputs = vector.expected["inputs"],
                  let expectedProof = vector.expected["proof"] else {
                Issue.record("Failed to parse expected outputs for \(vector.name)")
                continue
            }

            // Parse TypeScript-generated values
            guard let tsYDict = expectedInputs["y"],
                  let tsNonceStr = expectedInputs["nonce"]?.stringValue,
                  let tsAxDict = expectedProof["Ax"],
                  let tsSxStr = expectedProof["sx"]?.stringValue,
                  let tsNonce = BigInt(tsNonceStr, radix: 10),
                  let tsSx = BigInt(tsSxStr, radix: 10) else {
                Issue.record("Failed to parse TypeScript values for \(vector.name)")
                continue
            }

            let tsY = parsePoint(tsYDict)
            let tsAx = parsePoint(tsAxDict)

            // Validate TypeScript proof using Swift verifier
            let tsInputs = InputsRollover(
                y: tsY,
                nonce: tsNonce,
                prefixData: GeneralPrefixData(chainId: chainId, tongoAddress: tongoAddress)
            )
            let tsProof = ProofOfRollover(Ax: tsAx, sx: tsSx)

            // Verify TypeScript-generated proof is valid
            try verifyRollover(inputs: tsInputs, proof: tsProof)

            // Validate that Swift generates a valid proof too
            let swiftResult = try proveRollover(
                privateKey: privateKey,
                nonce: nonce,
                prefixData: GeneralPrefixData(chainId: chainId, tongoAddress: tongoAddress)
            )

            // Verify Swift-generated proof is valid
            try verifyRollover(inputs: swiftResult.inputs, proof: swiftResult.proof)

            // Validate both use the same public key (deterministic)
            #expect(swiftResult.inputs.y == tsY, "Public key mismatch for \(vector.name)")

            print("    ✓ \(vector.name): TypeScript proof verified, Swift proof verified, outputs match")
        }

        print("\n✅ All \(rolloverVectors.count) Rollover prover vectors validated successfully\n")
    }

    // MARK: - Ragequit Prover Tests

    @Test func testRagequitProverVectors() throws {
        let collection = try loadTestVectors()
        let ragequitVectors = collection.vectors.filter { $0.category == "ragequit_prover" }

        print("\n📦 Testing \(ragequitVectors.count) Ragequit prover vectors from TypeScript")

        for vector in ragequitVectors {
            print("  Testing: \(vector.name)")

            // Parse inputs
            guard let privateKeyStr = vector.inputs["privateKey"]?.stringValue,
                  let fullAmountStr = vector.inputs["fullAmount"]?.stringValue,
                  let sendToStr = vector.inputs["sendTo"]?.stringValue,
                  let randomStr = vector.inputs["random"]?.stringValue,
                  let nonceStr = vector.inputs["nonce"]?.stringValue,
                  let chainIdStr = vector.inputs["chainId"]?.stringValue,
                  let tongoAddressStr = vector.inputs["tongoAddress"]?.stringValue,
                  let privateKey = BigInt(privateKeyStr, radix: 10),
                  let fullAmount = BigInt(fullAmountStr, radix: 10),
                  let sendTo = BigInt(sendToStr, radix: 10),
                  let random = BigInt(randomStr, radix: 10),
                  let nonce = BigInt(nonceStr, radix: 10),
                  let chainId = BigInt(chainIdStr, radix: 10),
                  let tongoAddress = BigInt(tongoAddressStr, radix: 10) else {
                Issue.record("Failed to parse inputs for \(vector.name)")
                continue
            }

            // Create initial cipher balance
            let publicKey = GENERATOR.multiply(privateKey)
            let initialCipher = createCipherBalance(y: publicKey, amount: fullAmount, random: random)

            // Parse expected outputs
            guard let expectedInputs = vector.expected["inputs"],
                  let expectedProof = vector.expected["proof"],
                  let expectedNewBalance = vector.expected["newBalance"] else {
                Issue.record("Failed to parse expected outputs for \(vector.name)")
                continue
            }

            // Parse TypeScript values
            guard let tsYDict = expectedInputs["y"],
                  let tsNonceStr = expectedInputs["nonce"]?.stringValue,
                  let tsToStr = expectedInputs["to"]?.stringValue,
                  let tsAmountStr = expectedInputs["amount"]?.stringValue,
                  let tsCurrentBalance = expectedInputs["currentBalance"],
                  let tsAxDict = expectedProof["Ax"],
                  let tsARDict = expectedProof["AR"],
                  let tsSxStr = expectedProof["sx"]?.stringValue,
                  let tsNonce = BigInt(tsNonceStr, radix: 10),
                  let tsTo = BigInt(tsToStr, radix: 10),
                  let tsAmount = BigInt(tsAmountStr, radix: 10),
                  let tsSx = BigInt(tsSxStr, radix: 10) else {
                Issue.record("Failed to parse TypeScript values for \(vector.name)")
                continue
            }

            let tsY = parsePoint(tsYDict)
            let tsAx = parsePoint(tsAxDict)
            let tsAR = parsePoint(tsARDict)
            let tsCurrentBalanceCipher = parseCipherBalance(tsCurrentBalance)
            let tsNewBalance = parseCipherBalance(expectedNewBalance)

            // Validate TypeScript proof
            let tsInputs = InputsRagequit(
                y: tsY,
                nonce: tsNonce,
                to: tsTo,
                amount: tsAmount,
                currentBalance: tsCurrentBalanceCipher,
                prefixData: GeneralPrefixData(chainId: chainId, tongoAddress: tongoAddress)
            )
            let tsProof = ProofOfRagequit(Ax: tsAx, AR: tsAR, sx: tsSx)

            try verifyRagequit(inputs: tsInputs, proof: tsProof)

            // Validate Swift generates valid proof
            let swiftResult = try proveRagequit(
                privateKey: privateKey,
                initialCipherBalance: initialCipher,
                nonce: nonce,
                to: sendTo,
                fullAmount: fullAmount,
                prefixData: GeneralPrefixData(chainId: chainId, tongoAddress: tongoAddress)
            )

            try verifyRagequit(inputs: swiftResult.inputs, proof: swiftResult.proof)

            // Validate outputs match
            #expect(swiftResult.newBalance.L == tsNewBalance.L, "NewBalance.L mismatch for \(vector.name)")
            #expect(swiftResult.newBalance.R == tsNewBalance.R, "NewBalance.R mismatch for \(vector.name)")

            print("    ✓ \(vector.name): TypeScript proof verified, Swift proof verified, outputs match")
        }

        print("\n✅ All \(ragequitVectors.count) Ragequit prover vectors validated successfully\n")
    }

    // MARK: - Range Proof Tests

    @Test func testRangeProofVectors() throws {
        let collection = try loadTestVectors()
        let rangeVectors = collection.vectors.filter { $0.category == "range_proof" }

        print("\n📦 Testing \(rangeVectors.count) Range proof vectors from TypeScript")

        // Test only 4-bit for now due to performance (Range proof verification is slow for larger bit sizes)
        let testVectors = rangeVectors.filter { $0.name == "range_4bit" }

        print("  (Testing \(testVectors.count)/\(rangeVectors.count) vectors - 4-bit only for performance)")

        for vector in testVectors {
            print("  Testing: \(vector.name)")

            // Parse inputs
            guard let amountStr = vector.inputs["amount"]?.stringValue,
                  let bitSize = vector.inputs["bitSize"]?.value as? Int,
                  let prefixStr = vector.inputs["prefix"]?.stringValue,
                  let amount = BigInt(amountStr, radix: 10),
                  let prefix = BigInt(prefixStr, radix: 10) else {
                Issue.record("Failed to parse inputs for \(vector.name)")
                continue
            }

            // Parse expected outputs from TypeScript
            guard let expectedCommitments = vector.expected["commitments"]?.value as? [AnyCodable],
                  let expectedProofs = vector.expected["proofs"]?.value as? [AnyCodable],
                  let expectedRStr = vector.expected["r"]?.stringValue,
                  let expectedR = BigInt(expectedRStr, radix: 10) else {
                Issue.record("Failed to parse expected outputs for \(vector.name)")
                continue
            }

            // Parse TypeScript-generated commitments
            let tsCommitments = expectedCommitments.map { parsePoint($0) }

            // Parse TypeScript-generated proofs
            var tsProofs: [ProofOfBit] = []
            for proofAnyCodable in expectedProofs {
                guard let proofDict = proofAnyCodable.dictValue,
                      let A0 = proofDict["A0"],
                      let A1 = proofDict["A1"],
                      let c0Str = proofDict["c0"]?.stringValue,
                      let s0Str = proofDict["s0"]?.stringValue,
                      let s1Str = proofDict["s1"]?.stringValue,
                      let c0 = BigInt(c0Str, radix: 10),
                      let s0 = BigInt(s0Str, radix: 10),
                      let s1 = BigInt(s1Str, radix: 10) else {
                    Issue.record("Failed to parse proof for \(vector.name)")
                    continue
                }

                let proof = ProofOfBit(
                    A0: parsePoint(A0),
                    A1: parsePoint(A1),
                    c0: c0,
                    s0: s0,
                    s1: s1
                )
                tsProofs.append(proof)
            }

            let tsRange = Range(commitments: tsCommitments, proofs: tsProofs)

            // Verify TypeScript-generated proof
            let verificationResult = verifyRangeProof(
                rangeProof: tsRange,
                bitSize: bitSize,
                initialPrefix: prefix
            )

            guard verificationResult != nil else {
                Issue.record("TypeScript proof verification failed for \(vector.name)")
                continue
            }

            // Validate that Swift generates a valid proof too
            let swiftResult = try generateRangeProof(
                amount: amount,
                bitSize: bitSize,
                initialPrefix: prefix
            )

            // Verify Swift-generated proof is valid
            let swiftVerificationResult = verifyRangeProof(
                rangeProof: swiftResult.range,
                bitSize: bitSize,
                initialPrefix: prefix
            )

            guard swiftVerificationResult != nil else {
                Issue.record("Swift proof verification failed for \(vector.name)")
                continue
            }

            // Note: We cannot compare commitments/proofs directly because they use random values
            // But we can verify both proofs are valid
            print("    ✓ \(vector.name): TypeScript proof verified, Swift proof verified")
        }

        print("\n✅ All \(testVectors.count) Range proof vectors validated successfully\n")
    }

    // MARK: - Audit Prover Tests

    @Test func testAuditProverVectors() throws {
        let collection = try loadTestVectors()
        let auditVectors = collection.vectors.filter { $0.category == "audit_prover" }

        print("\n📦 Testing \(auditVectors.count) Audit prover vectors from TypeScript")

        for vector in auditVectors {
            print("  Testing: \(vector.name)")

            // Parse inputs
            guard let privateKeyStr = vector.inputs["privateKey"]?.stringValue,
                  let balanceStr = vector.inputs["balance"]?.stringValue,
                  let auditorPrivateKeyStr = vector.inputs["auditorPrivateKey"]?.stringValue,
                  let randomStr = vector.inputs["random"]?.stringValue,
                  let privateKey = BigInt(privateKeyStr, radix: 10),
                  let balance = BigInt(balanceStr, radix: 10),
                  let auditorPrivateKey = BigInt(auditorPrivateKeyStr, radix: 10),
                  let random = BigInt(randomStr, radix: 10) else {
                Issue.record("Failed to parse inputs for \(vector.name)")
                continue
            }

            // Parse expected outputs from TypeScript
            guard let expectedInputs = vector.expected["inputs"],
                  let expectedProof = vector.expected["proof"] else {
                Issue.record("Failed to parse expected outputs for \(vector.name)")
                continue
            }

            // Parse TypeScript-generated values
            guard let tsYDict = expectedInputs["y"],
                  let tsStoredBalance = expectedInputs["storedBalance"],
                  let tsAuditorPubKey = expectedInputs["auditorPubKey"],
                  let tsAuditedBalance = expectedInputs["auditedBalance"],
                  let tsAxDict = expectedProof["Ax"],
                  let tsAL0Dict = expectedProof["AL0"],
                  let tsAL1Dict = expectedProof["AL1"],
                  let tsAR1Dict = expectedProof["AR1"],
                  let tsSxStr = expectedProof["sx"]?.stringValue,
                  let tsSrStr = expectedProof["sr"]?.stringValue,
                  let tsSbStr = expectedProof["sb"]?.stringValue,
                  let tsSx = BigInt(tsSxStr, radix: 10),
                  let tsSr = BigInt(tsSrStr, radix: 10),
                  let tsSb = BigInt(tsSbStr, radix: 10) else {
                Issue.record("Failed to parse TypeScript values for \(vector.name)")
                continue
            }

            let tsY = parsePoint(tsYDict)
            let tsStoredBalanceCipher = parseCipherBalance(tsStoredBalance)
            let tsAuditorPubKeyPoint = parsePoint(tsAuditorPubKey)
            let tsAuditedBalanceCipher = parseCipherBalance(tsAuditedBalance)
            let tsAx = parsePoint(tsAxDict)
            let tsAL0 = parsePoint(tsAL0Dict)
            let tsAL1 = parsePoint(tsAL1Dict)
            let tsAR1 = parsePoint(tsAR1Dict)

            // Validate TypeScript proof using Swift verifier
            let tsInputs = InputsAudit(
                y: tsY,
                storedBalance: tsStoredBalanceCipher,
                auditorPubKey: tsAuditorPubKeyPoint,
                auditedBalance: tsAuditedBalanceCipher
            )
            let tsProof = ProofOfAudit(
                Ax: tsAx,
                AL0: tsAL0,
                AL1: tsAL1,
                AR1: tsAR1,
                sx: tsSx,
                sr: tsSr,
                sb: tsSb
            )

            // Verify TypeScript-generated proof is valid
            let tsValid = try verifyAudit(inputs: tsInputs, proof: tsProof)
            #expect(tsValid, "TypeScript proof verification failed for \(vector.name)")

            // Validate that Swift generates a valid proof too
            let publicKey = GENERATOR.multiply(privateKey)
            let auditorPubKey = GENERATOR.multiply(auditorPrivateKey)
            let initialCipher = createCipherBalance(y: publicKey, amount: balance, random: random)

            let swiftResult = try proveAudit(
                privateKey: privateKey,
                initialBalance: balance,
                initialCipherBalance: initialCipher,
                auditorPubKey: auditorPubKey
            )

            // Verify Swift-generated proof is valid
            let swiftValid = try verifyAudit(inputs: swiftResult.inputs, proof: swiftResult.proof)
            #expect(swiftValid, "Swift proof verification failed for \(vector.name)")

            // Validate both use the same public keys (deterministic)
            #expect(swiftResult.inputs.y == tsY, "Public key mismatch for \(vector.name)")
            #expect(swiftResult.inputs.auditorPubKey == tsAuditorPubKeyPoint, "Auditor public key mismatch for \(vector.name)")

            print("    ✓ \(vector.name): TypeScript proof verified, Swift proof verified, outputs match")
        }

        print("\n✅ All \(auditVectors.count) Audit prover vectors validated successfully\n")
    }

    // MARK: - Withdraw Prover Tests

    @Test func testWithdrawProverVectors() throws {
        let collection = try loadTestVectors()
        let withdrawVectors = collection.vectors.filter { $0.category == "withdraw_prover" }

        print("\n📦 Testing \(withdrawVectors.count) Withdraw prover vectors from TypeScript")

        for vector in withdrawVectors {
            print("  Testing: \(vector.name)")

            // Parse inputs
            guard let privateKeyStr = vector.inputs["privateKey"]?.stringValue,
                  let amountStr = vector.inputs["amount"]?.stringValue,
                  let balanceStr = vector.inputs["balance"]?.stringValue,
                  let sendToStr = vector.inputs["sendTo"]?.stringValue,
                  let randomStr = vector.inputs["random"]?.stringValue,
                  let nonceStr = vector.inputs["nonce"]?.stringValue,
                  let chainIdStr = vector.inputs["chainId"]?.stringValue,
                  let tongoAddressStr = vector.inputs["tongoAddress"]?.stringValue,
                  let bitSize = vector.inputs["bitSize"]?.value as? Int,
                  let privateKey = BigInt(privateKeyStr, radix: 10),
                  let amount = BigInt(amountStr, radix: 10),
                  let balance = BigInt(balanceStr, radix: 10),
                  let sendTo = BigInt(sendToStr, radix: 10),
                  let random = BigInt(randomStr, radix: 10),
                  let nonce = BigInt(nonceStr, radix: 10),
                  let chainId = BigInt(chainIdStr, radix: 10),
                  let tongoAddress = BigInt(tongoAddressStr, radix: 10) else {
                Issue.record("Failed to parse inputs for \(vector.name)")
                continue
            }

            // Parse expected outputs
            guard let expectedInputs = vector.expected["inputs"],
                  let expectedProof = vector.expected["proof"],
                  let expectedNewBalance = vector.expected["newBalance"] else {
                Issue.record("Failed to parse expected outputs for \(vector.name)")
                continue
            }

            // Parse TypeScript values
            guard let tsYDict = expectedInputs["y"],
                  let tsNonceStr = expectedInputs["nonce"]?.stringValue,
                  let tsToStr = expectedInputs["to"]?.stringValue,
                  let tsAmountStr = expectedInputs["amount"]?.stringValue,
                  let tsCurrentBalance = expectedInputs["currentBalance"],
                  let tsPrefixData = expectedInputs["prefixData"],
                  let tsAxDict = expectedProof["A_x"],
                  let tsArDict = expectedProof["A_r"],
                  let tsADict = expectedProof["A"],
                  let tsAvDict = expectedProof["A_v"],
                  let tsSxStr = expectedProof["sx"]?.stringValue,
                  let tsSbStr = expectedProof["sb"]?.stringValue,
                  let tsSrStr = expectedProof["sr"]?.stringValue,
                  let tsRauxDict = expectedProof["R_aux"],
                  let tsRangeDict = expectedProof["range"],
                  let tsNonce = BigInt(tsNonceStr, radix: 10),
                  let tsTo = BigInt(tsToStr, radix: 10),
                  let tsAmount = BigInt(tsAmountStr, radix: 10),
                  let tsSx = BigInt(tsSxStr, radix: 10),
                  let tsSb = BigInt(tsSbStr, radix: 10),
                  let tsSr = BigInt(tsSrStr, radix: 10) else {
                Issue.record("Failed to parse TypeScript values for \(vector.name)")
                continue
            }

            let tsY = parsePoint(tsYDict)
            let tsCurrentBalanceCipher = parseCipherBalance(tsCurrentBalance)
            let tsAx = parsePoint(tsAxDict)
            let tsAr = parsePoint(tsArDict)
            let tsA = parsePoint(tsADict)
            let tsAv = parsePoint(tsAvDict)
            let tsRaux = parsePoint(tsRauxDict)
            let tsNewBalance = parseCipherBalance(expectedNewBalance)

            // Parse range proof
            guard let tsRangeCommitmentsArray = tsRangeDict.dictValue?["commitments"]?.value as? [AnyCodable],
                  let tsRangeProofsArray = tsRangeDict.dictValue?["proofs"]?.value as? [AnyCodable] else {
                Issue.record("Failed to parse range proof for \(vector.name)")
                continue
            }

            let tsRangeCommitments = tsRangeCommitmentsArray.map { parsePoint($0) }

            var tsRangeProofs: [ProofOfBit] = []
            for proofAnyCodable in tsRangeProofsArray {
                guard let proofDict = proofAnyCodable.dictValue,
                      let A0 = proofDict["A0"],
                      let A1 = proofDict["A1"],
                      let c0Str = proofDict["c0"]?.stringValue,
                      let s0Str = proofDict["s0"]?.stringValue,
                      let s1Str = proofDict["s1"]?.stringValue,
                      let c0 = BigInt(c0Str, radix: 10),
                      let s0 = BigInt(s0Str, radix: 10),
                      let s1 = BigInt(s1Str, radix: 10) else {
                    Issue.record("Failed to parse bit proof for \(vector.name)")
                    continue
                }

                let proof = ProofOfBit(
                    A0: parsePoint(A0),
                    A1: parsePoint(A1),
                    c0: c0,
                    s0: s0,
                    s1: s1
                )
                tsRangeProofs.append(proof)
            }

            let tsRange = Range(commitments: tsRangeCommitments, proofs: tsRangeProofs)

            // Validate TypeScript proof
            let tsInputs = InputsWithdraw(
                y: tsY,
                nonce: tsNonce,
                to: tsTo,
                amount: tsAmount,
                currentBalance: tsCurrentBalanceCipher,
                bitSize: bitSize,
                prefixData: GeneralPrefixData(chainId: chainId, tongoAddress: tongoAddress)
            )
            let tsProof = ProofOfWithdraw(
                Ax: tsAx,
                Ar: tsAr,
                A: tsA,
                Av: tsAv,
                sx: tsSx,
                sb: tsSb,
                sr: tsSr,
                Raux: tsRaux,
                range: tsRange
            )

            let tsValid = try verifyWithdraw(inputs: tsInputs, proof: tsProof)
            #expect(tsValid, "TypeScript proof verification failed for \(vector.name)")

            // Validate Swift generates valid proof
            let publicKey = GENERATOR.multiply(privateKey)
            let initialCipher = createCipherBalance(y: publicKey, amount: balance, random: random)

            let swiftResult = try proveWithdraw(
                privateKey: privateKey,
                initialBalance: balance,
                amount: amount,
                to: sendTo,
                initialCipherBalance: initialCipher,
                nonce: nonce,
                bitSize: bitSize,
                prefixData: GeneralPrefixData(chainId: chainId, tongoAddress: tongoAddress)
            )

            let swiftValid = try verifyWithdraw(inputs: swiftResult.inputs, proof: swiftResult.proof)
            #expect(swiftValid, "Swift proof verification failed for \(vector.name)")

            // Validate outputs match
            #expect(swiftResult.newBalance.L == tsNewBalance.L, "NewBalance.L mismatch for \(vector.name)")
            #expect(swiftResult.newBalance.R == tsNewBalance.R, "NewBalance.R mismatch for \(vector.name)")

            print("    ✓ \(vector.name): TypeScript proof verified, Swift proof verified, outputs match")
        }

        print("\n✅ All \(withdrawVectors.count) Withdraw prover vectors validated successfully\n")
    }

    // MARK: - Transfer Prover Tests

    @Test func testTransferProverVectors() throws {
        let collection = try loadTestVectors()
        let transferVectors = collection.vectors.filter { $0.category == "transfer_prover" }

        print("\n📦 Testing \(transferVectors.count) Transfer prover vectors from TypeScript")

        for vector in transferVectors {
            print("  Testing: \(vector.name)")

            // Parse inputs
            guard let senderPrivateKeyStr = vector.inputs["senderPrivateKey"]?.stringValue,
                  let receiverPrivateKeyStr = vector.inputs["receiverPrivateKey"]?.stringValue,
                  let amountStr = vector.inputs["amount"]?.stringValue,
                  let balanceStr = vector.inputs["balance"]?.stringValue,
                  let randomStr = vector.inputs["random"]?.stringValue,
                  let nonceStr = vector.inputs["nonce"]?.stringValue,
                  let chainIdStr = vector.inputs["chainId"]?.stringValue,
                  let tongoAddressStr = vector.inputs["tongoAddress"]?.stringValue,
                  let bitSize = vector.inputs["bitSize"]?.value as? Int,
                  let senderPrivateKey = BigInt(senderPrivateKeyStr, radix: 10),
                  let receiverPrivateKey = BigInt(receiverPrivateKeyStr, radix: 10),
                  let amount = BigInt(amountStr, radix: 10),
                  let balance = BigInt(balanceStr, radix: 10),
                  let random = BigInt(randomStr, radix: 10),
                  let nonce = BigInt(nonceStr, radix: 10),
                  let chainId = BigInt(chainIdStr, radix: 10),
                  let tongoAddress = BigInt(tongoAddressStr, radix: 10) else {
                Issue.record("Failed to parse inputs for \(vector.name)")
                continue
            }

            // Parse expected outputs
            guard let expectedInputs = vector.expected["inputs"],
                  let expectedProof = vector.expected["proof"],
                  let expectedNewBalance = vector.expected["newBalance"] else {
                Issue.record("Failed to parse expected outputs for \(vector.name)")
                continue
            }

            // Parse TypeScript values - inputs
            guard let tsFromDict = expectedInputs["from"],
                  let tsToDict = expectedInputs["to"],
                  let tsNonceStr = expectedInputs["nonce"]?.stringValue,
                  let tsCurrentBalance = expectedInputs["currentBalance"],
                  let tsTransferBalance = expectedInputs["transferBalance"],
                  let tsTransferBalanceSelf = expectedInputs["transferBalanceSelf"],
                  let tsNonce = BigInt(tsNonceStr, radix: 10) else {
                Issue.record("Failed to parse TypeScript input values for \(vector.name)")
                continue
            }

            // Parse TypeScript values - proof scalars
            guard let tsAxDict = expectedProof["A_x"],
                  let tsArDict = expectedProof["A_r"],
                  let tsAr2Dict = expectedProof["A_r2"],
                  let tsAbDict = expectedProof["A_b"],
                  let tsAb2Dict = expectedProof["A_b2"],
                  let tsAvDict = expectedProof["A_v"],
                  let tsAv2Dict = expectedProof["A_v2"],
                  let tsAbarDict = expectedProof["A_bar"],
                  let tsSxStr = expectedProof["s_x"]?.stringValue,
                  let tsSrStr = expectedProof["s_r"]?.stringValue,
                  let tsSbStr = expectedProof["s_b"]?.stringValue,
                  let tsSb2Str = expectedProof["s_b2"]?.stringValue,
                  let tsSr2Str = expectedProof["s_r2"]?.stringValue,
                  let tsRauxDict = expectedProof["R_aux"],
                  let tsRangeDict = expectedProof["range"],
                  let tsRaux2Dict = expectedProof["R_aux2"],
                  let tsRange2Dict = expectedProof["range2"],
                  let tsSx = BigInt(tsSxStr, radix: 10),
                  let tsSr = BigInt(tsSrStr, radix: 10),
                  let tsSb = BigInt(tsSbStr, radix: 10),
                  let tsSb2 = BigInt(tsSb2Str, radix: 10),
                  let tsSr2 = BigInt(tsSr2Str, radix: 10) else {
                Issue.record("Failed to parse TypeScript proof values for \(vector.name)")
                continue
            }

            let tsFrom = parsePoint(tsFromDict)
            let tsTo = parsePoint(tsToDict)
            let tsCurrentBalanceCipher = parseCipherBalance(tsCurrentBalance)
            let tsTransferBalanceCipher = parseCipherBalance(tsTransferBalance)
            let tsTransferBalanceSelfCipher = parseCipherBalance(tsTransferBalanceSelf)
            let tsAx = parsePoint(tsAxDict)
            let tsAr = parsePoint(tsArDict)
            let tsAr2 = parsePoint(tsAr2Dict)
            let tsAb = parsePoint(tsAbDict)
            let tsAb2 = parsePoint(tsAb2Dict)
            let tsAv = parsePoint(tsAvDict)
            let tsAv2 = parsePoint(tsAv2Dict)
            let tsAbar = parsePoint(tsAbarDict)
            let tsRaux = parsePoint(tsRauxDict)
            let tsRaux2 = parsePoint(tsRaux2Dict)
            let tsNewBalance = parseCipherBalance(expectedNewBalance)

            // Parse first range proof
            guard let tsRangeCommitmentsArray = tsRangeDict.dictValue?["commitments"]?.value as? [AnyCodable],
                  let tsRangeProofsArray = tsRangeDict.dictValue?["proofs"]?.value as? [AnyCodable] else {
                Issue.record("Failed to parse range proof for \(vector.name)")
                continue
            }

            let tsRangeCommitments = tsRangeCommitmentsArray.map { parsePoint($0) }
            var tsRangeProofs: [ProofOfBit] = []
            for proofAnyCodable in tsRangeProofsArray {
                guard let proofDict = proofAnyCodable.dictValue,
                      let A0 = proofDict["A0"],
                      let A1 = proofDict["A1"],
                      let c0Str = proofDict["c0"]?.stringValue,
                      let s0Str = proofDict["s0"]?.stringValue,
                      let s1Str = proofDict["s1"]?.stringValue,
                      let c0 = BigInt(c0Str, radix: 10),
                      let s0 = BigInt(s0Str, radix: 10),
                      let s1 = BigInt(s1Str, radix: 10) else {
                    Issue.record("Failed to parse bit proof for \(vector.name)")
                    continue
                }
                tsRangeProofs.append(ProofOfBit(A0: parsePoint(A0), A1: parsePoint(A1), c0: c0, s0: s0, s1: s1))
            }
            let tsRange = Range(commitments: tsRangeCommitments, proofs: tsRangeProofs)

            // Parse second range proof
            guard let tsRange2CommitmentsArray = tsRange2Dict.dictValue?["commitments"]?.value as? [AnyCodable],
                  let tsRange2ProofsArray = tsRange2Dict.dictValue?["proofs"]?.value as? [AnyCodable] else {
                Issue.record("Failed to parse range2 proof for \(vector.name)")
                continue
            }

            let tsRange2Commitments = tsRange2CommitmentsArray.map { parsePoint($0) }
            var tsRange2Proofs: [ProofOfBit] = []
            for proofAnyCodable in tsRange2ProofsArray {
                guard let proofDict = proofAnyCodable.dictValue,
                      let A0 = proofDict["A0"],
                      let A1 = proofDict["A1"],
                      let c0Str = proofDict["c0"]?.stringValue,
                      let s0Str = proofDict["s0"]?.stringValue,
                      let s1Str = proofDict["s1"]?.stringValue,
                      let c0 = BigInt(c0Str, radix: 10),
                      let s0 = BigInt(s0Str, radix: 10),
                      let s1 = BigInt(s1Str, radix: 10) else {
                    Issue.record("Failed to parse bit proof 2 for \(vector.name)")
                    continue
                }
                tsRange2Proofs.append(ProofOfBit(A0: parsePoint(A0), A1: parsePoint(A1), c0: c0, s0: s0, s1: s1))
            }
            let tsRange2 = Range(commitments: tsRange2Commitments, proofs: tsRange2Proofs)

            // Validate TypeScript proof
            let tsInputs = InputsTransfer(
                from: tsFrom,
                to: tsTo,
                nonce: tsNonce,
                currentBalance: tsCurrentBalanceCipher,
                transferBalance: tsTransferBalanceCipher,
                transferBalanceSelf: tsTransferBalanceSelfCipher,
                bitSize: bitSize,
                prefixData: GeneralPrefixData(chainId: chainId, tongoAddress: tongoAddress)
            )
            let tsProof = ProofOfTransfer(
                Ax: tsAx,
                Ar: tsAr,
                Ar2: tsAr2,
                Ab: tsAb,
                Ab2: tsAb2,
                Av: tsAv,
                Av2: tsAv2,
                Abar: tsAbar,
                sx: tsSx,
                sr: tsSr,
                sb: tsSb,
                sb2: tsSb2,
                sr2: tsSr2,
                Raux: tsRaux,
                range: tsRange,
                Raux2: tsRaux2,
                range2: tsRange2
            )

            let tsValid = try verifyTransfer(inputs: tsInputs, proof: tsProof)
            #expect(tsValid, "TypeScript proof verification failed for \(vector.name)")

            // Validate Swift generates valid proof
            let senderPublicKey = GENERATOR.multiply(senderPrivateKey)
            let receiverPublicKey = GENERATOR.multiply(receiverPrivateKey)
            let initialCipher = createCipherBalance(y: senderPublicKey, amount: balance, random: random)

            let swiftResult = try proveTransfer(
                privateKey: senderPrivateKey,
                to: receiverPublicKey,
                initialBalance: balance,
                amountToTransfer: amount,
                initialCipherBalance: initialCipher,
                nonce: nonce,
                bitSize: bitSize,
                prefixData: GeneralPrefixData(chainId: chainId, tongoAddress: tongoAddress)
            )

            let swiftValid = try verifyTransfer(inputs: swiftResult.inputs, proof: swiftResult.proof)
            #expect(swiftValid, "Swift proof verification failed for \(vector.name)")

            // Validate outputs match (normalize to affine coordinates for comparison)
            let swiftL = swiftResult.newBalance.L.toAffine()
            let tsL = tsNewBalance.L.toAffine()
            let swiftR = swiftResult.newBalance.R.toAffine()
            let tsR = tsNewBalance.R.toAffine()

            #expect(swiftL.x == tsL.x && swiftL.y == tsL.y, "NewBalance.L mismatch for \(vector.name)")
            #expect(swiftR.x == tsR.x && swiftR.y == tsR.y, "NewBalance.R mismatch for \(vector.name)")

            print("    ✓ \(vector.name): TypeScript proof verified, Swift proof verified, outputs match")
        }

        print("\n✅ All \(transferVectors.count) Transfer prover vectors validated successfully\n")
    }
}
