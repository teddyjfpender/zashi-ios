import Testing
import BigInt
@testable import Tongo
@testable import SHE

/**
 * Constants Tests
 * Validates that Swift constants match TypeScript reference exactly
 * Reference: typescript-reference/tongo-sdk/src/constants.ts
 */

struct ConstantsTests {

    /// Verify CURVE_ORDER matches TypeScript CURVE.n
    @Test func curveOrderMatchesTypeScript() {
        // From @scure/starknet CURVE.n
        let expectedOrder = BigInt("3618502788666131213697322783095070105526743751716087489154079457884512865583")
        #expect(SHE.CURVE_ORDER == expectedOrder)
    }

    /// Verify GENERATOR matches TypeScript (CURVE.Gx, CURVE.Gy)
    @Test func generatorMatchesTypeScript() {
        // From @scure/starknet CURVE.Gx and CURVE.Gy
        let expectedGx = BigInt("874739451078007766457464989774322083649278607533249481151382481072868806602")
        let expectedGy = BigInt("152666792071518830868575557812948353041420400780739481342941381225525861407")

        let affine = GENERATOR.toAffine()
        #expect(affine.x == expectedGx)
        #expect(affine.y == expectedGy)
    }

    /// Verify SECONDARY_GENERATOR matches TypeScript constant
    /// Reference: typescript-reference/tongo-sdk/src/constants.ts:6-10
    @Test func secondaryGeneratorMatchesTypeScript() {
        let expectedX = BigInt("627088272801405713560985229077786158610581355215145837257248988047835443922")
        let expectedY = BigInt("962306405833205337611861169387935900858447421343428280515103558221889311122")

        let affine = SECONDARY_GENERATOR.toAffine()
        #expect(affine.x == expectedX)
        #expect(affine.y == expectedY)
    }

    /// Verify SECONDARY_GENERATOR is on the curve
    @Test func secondaryGeneratorOnCurve() {
        let affine = SECONDARY_GENERATOR.toAffine()

        // Verify curve equation: y² = x³ + ax + b (mod p)
        let lhs = StarkCurve.fieldMul(affine.y, affine.y)
        let rhs = StarkCurve.fieldAdd(
            StarkCurve.fieldMul(StarkCurve.fieldMul(affine.x, affine.x), affine.x),
            StarkCurve.fieldAdd(
                StarkCurve.fieldMul(StarkCurve.a, affine.x),
                StarkCurve.b
            )
        )
        #expect(lhs == rhs)
    }

    /// Verify generators are different points
    @Test func generatorsAreDifferent() {
        #expect(GENERATOR != SECONDARY_GENERATOR)
    }
}
