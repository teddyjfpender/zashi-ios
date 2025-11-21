// SHE - Somewhat Homomorphic Encryption
// Homomorphic Encryption over the Stark curve

// Re-export all public APIs

// Core types and constants
@_exported import struct BigInt.BigInt

// Constants
public let curveOrder = CURVE_ORDER

// Curve and types
public typealias StarkProjectivePoint = ProjectivePoint
public typealias StarkAffinePoint = AffinePoint

// Generator points
public let starkGenerator = StarkCurve.generator

// Utilities
public let generateRandomScalar = generateRandom
public let isInCurveOrder = inCurveOrder
public let modOrder = reduceModuloOrder
public let challenge = computeChallenge
public let computeResponse = computeS

// Protocols - POE
public typealias POEInputs = PoeInputs
public typealias POEProof = PoeProof
public typealias POEProofWithPrefix = PoeProofWithPrefix
public let POEVerify = poeVerify
public let POEVerifyWithPrefix = poeVerifyWithPrefix
public let POEProve = poeProve

// Protocols - POE2
public typealias POE2Inputs = Poe2Inputs
public typealias POE2Proof = Poe2Proof
public typealias POE2ProofWithPrefix = Poe2ProofWithPrefix
public let POE2Verify = poe2Verify
public let POE2VerifyWithPrefix = poe2VerifyWithPrefix
public let POE2Prove = poe2Prove

// Protocols - ElGamal (types already public, just export functions)
public let ElGamalVerify = elGamalVerify
public let ElGamalVerifyWithPrefix = elGamalVerifyWithPrefix
public let ElGamalProve = elGamalProve
