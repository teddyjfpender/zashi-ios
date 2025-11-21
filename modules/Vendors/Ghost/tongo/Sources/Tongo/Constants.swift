import Foundation
import BigInt
import Starknet
import SHE

// Note: CURVE_ORDER is defined in SHE module and available for use
// Matches TypeScript CURVE_ORDER from @scure/starknet

/// Primary generator point for Stark curve
/// Reference: typescript-reference/tongo-sdk/src/constants.ts:5
public let GENERATOR: ProjectivePoint = StarkCurve.generator

/// Secondary generator point used in protocols
/// Reference: typescript-reference/tongo-sdk/src/constants.ts:6-10
/// x: 627088272801405713560985229077786158610581355215145837257248988047835443922
/// y: 962306405833205337611861169387935900858447421343428280515103558221889311122
public let SECONDARY_GENERATOR: ProjectivePoint = ProjectivePoint(
    x: BigInt("627088272801405713560985229077786158610581355215145837257248988047835443922"),
    y: BigInt("962306405833205337611861169387935900858447421343428280515103558221889311122"),
    z: 1
)
