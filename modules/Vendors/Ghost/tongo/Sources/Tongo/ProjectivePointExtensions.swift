import Foundation
import BigInt
import SHE

// MARK: - ProjectivePoint Serialization Extensions

extension ProjectivePoint {

    /// Converts point to raw bytes in compressed or uncompressed format
    /// Compressed format: 0x02/0x03 + x (33 bytes)
    /// Uncompressed format: 0x04 + x + y (65 bytes)
    ///
    /// - Parameter compressed: Whether to use compressed format (default: true)
    /// - Returns: Byte array representation
    public func toRawBytes(compressed: Bool = true) -> [UInt8] {
        let affine = self.toAffine()

        if compressed {
            // Compressed format: prefix (0x02 or 0x03) + x coordinate
            let prefix: UInt8 = (affine.y & 1) == 0 ? 0x02 : 0x03
            let xBytes = affine.x.serialize()

            // Ensure x is 32 bytes
            var result = [UInt8](repeating: 0, count: 33)
            result[0] = prefix
            let xBytesArray = Array(xBytes)
            let xBytesTrimmed = xBytesArray.count > 32 ? Array(xBytesArray.suffix(32)) : xBytesArray
            result.replaceSubrange((33 - xBytesTrimmed.count)..<33, with: xBytesTrimmed)
            return result
        } else {
            // Uncompressed format: 0x04 + x + y
            let xBytes = affine.x.serialize()
            let yBytes = affine.y.serialize()

            var result = [UInt8](repeating: 0, count: 65)
            result[0] = 0x04

            let xBytesArray = Array(xBytes)
            let yBytesArray = Array(yBytes)
            let xBytesTrimmed = xBytesArray.count > 32 ? Array(xBytesArray.suffix(32)) : xBytesArray
            let yBytesTrimmed = yBytesArray.count > 32 ? Array(yBytesArray.suffix(32)) : yBytesArray

            result.replaceSubrange((33 - xBytesTrimmed.count)..<33, with: xBytesTrimmed)
            result.replaceSubrange((65 - yBytesTrimmed.count)..<65, with: yBytesTrimmed)
            return result
        }
    }

    /// Creates a ProjectivePoint from hex string (compressed or uncompressed)
    ///
    /// - Parameter hex: Hex string representation
    /// - Returns: ProjectivePoint
    /// - Throws: Error if hex is invalid
    public static func fromHex(_ hex: String) throws -> ProjectivePoint {
        let cleanHex = hex.replacingOccurrences(of: "0x", with: "")
        let bytes = try hexStringToBytes(cleanHex)

        guard let firstByte = bytes.first else {
            throw TongoError.invalidPoint
        }

        if firstByte == 0x04 {
            // Uncompressed format
            guard bytes.count == 65 else {
                throw TongoError.invalidPoint
            }
            let xBytes = Array(bytes[1..<33])
            let yBytes = Array(bytes[33..<65])
            let x = BigInt(Data(xBytes))
            let y = BigInt(Data(yBytes))
            return ProjectivePoint(x: x, y: y, z: 1)

        } else if firstByte == 0x02 || firstByte == 0x03 {
            // Compressed format
            guard bytes.count == 33 else {
                throw TongoError.invalidPoint
            }
            let xBytes = Array(bytes[1..<33])
            let x = BigInt(Data(xBytes))

            // Compute y from x using curve equation: y² = x³ + ax + b
            let x2 = StarkCurve.fieldMul(x, x)
            let x3 = StarkCurve.fieldMul(x2, x)
            let ax = StarkCurve.fieldMul(StarkCurve.a, x)
            let rhs = StarkCurve.fieldAdd(StarkCurve.fieldAdd(x3, ax), StarkCurve.b)

            // Compute square root (Tonelli-Shanks would be needed, but for now use a simpler approach)
            // For Stark curve, we can use the fact that p ≡ 3 (mod 4), so sqrt is (rhs)^((p+1)/4)
            let p = StarkCurve.fieldPrime
            let exp = (p + 1) / 4
            var y = powMod(rhs, exp, p)

            // Choose the correct root based on parity
            let yParity = (y & 1) == 0 ? 0 : 1
            let expectedParity = firstByte == 0x02 ? 0 : 1
            if yParity != expectedParity {
                y = StarkCurve.fieldNeg(y)
            }

            return ProjectivePoint(x: x, y: y, z: 1)

        } else {
            throw TongoError.invalidPoint
        }
    }
}

// MARK: - Helper Functions

/// Converts hex string to byte array
private func hexStringToBytes(_ hex: String) throws -> [UInt8] {
    guard hex.count % 2 == 0 else {
        throw TongoError.invalidPoint
    }

    var bytes = [UInt8]()
    var index = hex.startIndex

    while index < hex.endIndex {
        let nextIndex = hex.index(index, offsetBy: 2)
        let byteString = hex[index..<nextIndex]
        guard let byte = UInt8(byteString, radix: 16) else {
            throw TongoError.invalidPoint
        }
        bytes.append(byte)
        index = nextIndex
    }

    return bytes
}

/// Modular exponentiation: base^exp mod modulus
private func powMod(_ base: BigInt, _ exp: BigInt, _ modulus: BigInt) -> BigInt {
    if exp == 0 { return BigInt(1) }
    if exp == 1 { return base % modulus }

    var result = BigInt(1)
    var b = base % modulus
    var e = exp

    while e > 0 {
        if e & 1 == 1 {
            result = (result * b) % modulus
        }
        b = (b * b) % modulus
        e >>= 1
    }

    return result
}
