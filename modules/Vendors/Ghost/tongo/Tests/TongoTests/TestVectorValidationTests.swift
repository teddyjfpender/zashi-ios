import Testing
import Foundation
import BigInt
@testable import Tongo
@testable import SHE

/// Test vectors generated from TypeScript reference implementation
/// Location: typescript-reference/comprehensive-test-vectors.json
struct TestVectorValidationTests {

    // MARK: - Test Vector Models

    struct TestVectorCollection: Codable {
        let generated: String
        let platform: String
        let description: String
        let totalVectors: Int
        let vectors: [TestVector]
    }

    struct TestVector: Codable {
        let category: String
        let name: String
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
            .appendingPathComponent("comprehensive-test-vectors.json")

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

    // MARK: - Point Arithmetic Tests

    @Test func testPointArithmeticVectors() throws {
        let collection = try loadTestVectors()
        let pointVectors = collection.vectors.filter { $0.category == "point_arithmetic" }

        print("Testing \(pointVectors.count) point arithmetic test vectors...")

        for vector in pointVectors {
            guard let scalarStr = vector.inputs["scalar"]?.stringValue,
                  let scalar = BigInt(scalarStr, radix: 10),
                  let expectedX = vector.expected["x"]?.stringValue,
                  let expectedY = vector.expected["y"]?.stringValue else {
                continue
            }

            let result = GENERATOR.multiply(scalar)
            let affine = result.toAffine()

            let expectedXBig = BigInt(expectedX, radix: 10)!
            let expectedYBig = BigInt(expectedY, radix: 10)!

            #expect(affine.x == expectedXBig,
                   "Point multiplication \(vector.name): x coordinate mismatch")
            #expect(affine.y == expectedYBig,
                   "Point multiplication \(vector.name): y coordinate mismatch")

            print("  ✓ \(vector.name)")
        }

        print("✅ All point arithmetic tests passed")
    }

    // MARK: - POE Protocol Tests

    @Test func testPOEProtocolVectors() throws {
        let collection = try loadTestVectors()
        let poeVectors = collection.vectors.filter { $0.category == "poe_protocol" }

        print("Testing \(poeVectors.count) POE protocol test vectors...")

        for vector in poeVectors {
            guard let xStr = vector.inputs["x"]?.stringValue,
                  let prefixStr = vector.inputs["prefix"]?.stringValue,
                  let x = BigInt(xStr, radix: 10),
                  let prefix = BigInt(prefixStr, radix: 10),
                  let expectedY = vector.expected["y"],
                  let expectedProof = vector.expected["proof"] else {
                continue
            }

            // Compute y = x * G
            let y = GENERATOR.multiply(x)
            let yAffine = y.toAffine()

            // Validate y matches expected
            let expectedYPoint = parsePoint(expectedY)
            let expectedYAffine = expectedYPoint.toAffine()

            #expect(yAffine.x == expectedYAffine.x,
                   "POE \(vector.name): y.x mismatch")
            #expect(yAffine.y == expectedYAffine.y,
                   "POE \(vector.name): y.y mismatch")

            // Verify the proof structure
            guard let expectedA = expectedProof["A"],
                  let expectedS = expectedProof["s"]?.stringValue,
                  let expectedC = expectedProof["c"]?.stringValue,
                  let s = BigInt(expectedS, radix: 10),
                  let c = BigInt(expectedC, radix: 10) else {
                continue
            }

            let A = parsePoint(expectedA)

            // Verify: s*G + c*y == A
            let lhs = GENERATOR.multiply(s).add(y.multiply(c))

            #expect(lhs.toAffine().x == A.toAffine().x,
                   "POE \(vector.name): verification failed (x)")
            #expect(lhs.toAffine().y == A.toAffine().y,
                   "POE \(vector.name): verification failed (y)")

            print("  ✓ \(vector.name)")
        }

        print("✅ All POE protocol tests passed")
    }

    // MARK: - POE2 Protocol Tests

    @Test func testPOE2ProtocolVectors() throws {
        let collection = try loadTestVectors()
        let poe2Vectors = collection.vectors.filter { $0.category == "poe2_protocol" }

        print("Testing \(poe2Vectors.count) POE2 protocol test vectors...")

        for vector in poe2Vectors {
            guard let x1Str = vector.inputs["x1"]?.stringValue,
                  let x2Str = vector.inputs["x2"]?.stringValue,
                  let prefixStr = vector.inputs["prefix"]?.stringValue,
                  let x1 = BigInt(x1Str, radix: 10),
                  let x2 = BigInt(x2Str, radix: 10),
                  let prefix = BigInt(prefixStr, radix: 10),
                  let expectedY = vector.expected["y"],
                  let expectedProof = vector.expected["proof"] else {
                continue
            }

            // Compute y = x1*G + x2*H
            let y = GENERATOR.multiply(x1).add(SECONDARY_GENERATOR.multiply(x2))
            let yAffine = y.toAffine()

            // Validate y matches expected
            let expectedYPoint = parsePoint(expectedY)
            let expectedYAffine = expectedYPoint.toAffine()

            #expect(yAffine.x == expectedYAffine.x,
                   "POE2 \(vector.name): y.x mismatch")
            #expect(yAffine.y == expectedYAffine.y,
                   "POE2 \(vector.name): y.y mismatch")

            // Verify the proof structure
            guard let expectedA = expectedProof["A"],
                  let expectedS1 = expectedProof["s1"]?.stringValue,
                  let expectedS2 = expectedProof["s2"]?.stringValue,
                  let expectedC = expectedProof["c"]?.stringValue,
                  let s1 = BigInt(expectedS1, radix: 10),
                  let s2 = BigInt(expectedS2, radix: 10),
                  let c = BigInt(expectedC, radix: 10) else {
                continue
            }

            let A = parsePoint(expectedA)

            // Verify: s1*G + s2*H + c*y == A
            let lhs = GENERATOR.multiply(s1)
                .add(SECONDARY_GENERATOR.multiply(s2))
                .add(y.multiply(c))

            #expect(lhs.toAffine().x == A.toAffine().x,
                   "POE2 \(vector.name): verification failed (x)")
            #expect(lhs.toAffine().y == A.toAffine().y,
                   "POE2 \(vector.name): verification failed (y)")

            print("  ✓ \(vector.name)")
        }

        print("✅ All POE2 protocol tests passed")
    }

    // MARK: - ElGamal Protocol Tests

    @Test func testElGamalProtocolVectors() throws {
        let collection = try loadTestVectors()
        let elgamalVectors = collection.vectors.filter { $0.category == "elgamal_protocol" }

        print("Testing \(elgamalVectors.count) ElGamal protocol test vectors...")

        for vector in elgamalVectors {
            guard let messageStr = vector.inputs["message"]?.stringValue,
                  let randomStr = vector.inputs["random"]?.stringValue,
                  let prefixStr = vector.inputs["prefix"]?.stringValue,
                  let message = BigInt(messageStr, radix: 10),
                  let random = BigInt(randomStr, radix: 10),
                  let prefix = BigInt(prefixStr, radix: 10),
                  let expectedL = vector.expected["L"],
                  let expectedR = vector.expected["R"],
                  let expectedProof = vector.expected["proof"] else {
                continue
            }

            // Compute cipher: L = message*G + random*H, R = random*G
            let L = GENERATOR.multiply(message).add(SECONDARY_GENERATOR.multiply(random))
            let R = GENERATOR.multiply(random)

            // Validate L and R match expected
            let expectedLPoint = parsePoint(expectedL)
            let expectedRPoint = parsePoint(expectedR)

            #expect(L.toAffine().x == expectedLPoint.toAffine().x,
                   "ElGamal \(vector.name): L.x mismatch")
            #expect(L.toAffine().y == expectedLPoint.toAffine().y,
                   "ElGamal \(vector.name): L.y mismatch")
            #expect(R.toAffine().x == expectedRPoint.toAffine().x,
                   "ElGamal \(vector.name): R.x mismatch")
            #expect(R.toAffine().y == expectedRPoint.toAffine().y,
                   "ElGamal \(vector.name): R.y mismatch")

            // Verify the proof structure
            guard let expectedAL = expectedProof["AL"],
                  let expectedAR = expectedProof["AR"],
                  let expectedSb = expectedProof["sb"]?.stringValue,
                  let expectedSr = expectedProof["sr"]?.stringValue,
                  let expectedC = expectedProof["c"]?.stringValue,
                  let sb = BigInt(expectedSb, radix: 10),
                  let sr = BigInt(expectedSr, radix: 10),
                  let c = BigInt(expectedC, radix: 10) else {
                continue
            }

            let AL = parsePoint(expectedAL)
            let AR = parsePoint(expectedAR)

            // Verify: sb*G + sr*H + c*L == AL
            let lhsL = GENERATOR.multiply(sb)
                .add(SECONDARY_GENERATOR.multiply(sr))
                .add(L.multiply(c))

            #expect(lhsL.toAffine().x == AL.toAffine().x,
                   "ElGamal \(vector.name): AL verification failed (x)")
            #expect(lhsL.toAffine().y == AL.toAffine().y,
                   "ElGamal \(vector.name): AL verification failed (y)")

            // Verify: sr*G + c*R == AR
            let lhsR = GENERATOR.multiply(sr).add(R.multiply(c))

            #expect(lhsR.toAffine().x == AR.toAffine().x,
                   "ElGamal \(vector.name): AR verification failed (x)")
            #expect(lhsR.toAffine().y == AR.toAffine().y,
                   "ElGamal \(vector.name): AR verification failed (y)")

            print("  ✓ \(vector.name)")
        }

        print("✅ All ElGamal protocol tests passed")
    }
}
