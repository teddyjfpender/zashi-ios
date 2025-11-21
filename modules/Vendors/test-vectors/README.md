# Test Vectors

Reference test vectors for validating cryptographic implementation parity between TypeScript and Swift.

## Purpose

These test vectors ensure that the Swift implementation of Ghost's cryptographic primitives produces identical results to the TypeScript reference implementation. They serve as:

1. **Regression Detection**: Any code changes that break parity will fail these tests
2. **Cross-Platform Validation**: Proves Swift and TypeScript implementations are equivalent
3. **Living Documentation**: Specifies correct behavior for cryptographic operations
4. **CI Integration**: Machine-readable format for automated testing

## Files

### comprehensive-test-vectors.json

Complete test vector dataset containing 16 test cases:

- **Point Arithmetic** (7 vectors): Validates scalar multiplication produces identical elliptic curve points
- **POE Protocol** (3 vectors): Proof of Exponent Schnorr protocol
- **POE2 Protocol** (3 vectors): Two-exponent Schnorr protocol (used in ElGamal)
- **ElGamal Protocol** (3 vectors): Homomorphic encryption with zero-knowledge proofs

Each test vector includes:
- **inputs**: All parameters needed to execute the operation
- **expected**: Complete output including proof structures (commitments, responses, challenges)

### PLAN.md

Planning document detailing:
- Test vector generation strategy
- Coverage requirements for all 7 provers
- Implementation phases
- Success criteria

### SUMMARY.md

Comprehensive summary of test vector validation results:
- What was validated (all 144 tests passing)
- Methodology used
- Parity confirmation metrics
- Files created/modified

## How They Were Generated

Test vectors were generated from the TypeScript reference implementation using `@scure/starknet` for cryptographic primitives.

The generator script (`typescript-reference/comprehensive-vectors.ts`) is intentionally kept separate as it requires the TypeScript development environment. The output (this JSON file) is platform-agnostic and sufficient for validation.

## How To Use

### Swift Testing

The test vectors are automatically loaded by `TestVectorValidationTests.swift`:

```bash
cd packages/tongo
swift test -c release --filter TestVectorValidationTests
```

Expected output:
```
✅ testPointArithmeticVectors() - 7 vectors validated
✅ testPOEProtocolVectors() - 3 vectors validated
✅ testPOE2ProtocolVectors() - 3 vectors validated
✅ testElGamalProtocolVectors() - 3 vectors validated
```

### Manual Validation

The JSON structure allows manual validation:

```json
{
  "category": "point_arithmetic",
  "name": "multiply_7",
  "inputs": {
    "scalar": "7",
    "base": "GENERATOR"
  },
  "expected": {
    "x": "3285470181182513595299391888669018264373825695633626141263541088056464172983",
    "y": "407217118062758744964593760322705378299439026911040607736478266570367095223"
  }
}
```

To verify: Compute `7 * G` and compare coordinates.

## Cryptographic Operations Covered

### Point Arithmetic
Validates elliptic curve point operations on the Stark curve.

**Test Case Example**: `multiply_7`
- Input: scalar = 7
- Compute: 7 × G (where G is the generator point)
- Validate: Resulting point coordinates match expected values

### POE (Proof of Exponent)
Validates Schnorr protocol for proving knowledge of discrete logarithm.

**Protocol**: Prove knowledge of `x` such that `y = x * G`
- Commitment: `A = k * G` (random k)
- Challenge: `c = Hash(prefix, A)`
- Response: `s = k - x * c`
- Verification: `s * G + c * y == A`

### POE2 (Two Exponents)
Validates Schnorr protocol for two-base discrete logarithm.

**Protocol**: Prove knowledge of `(x1, x2)` such that `y = x1*G + x2*H`
- Commitment: `A = k*G + k*H`
- Challenge: `c = Hash(prefix, A)`
- Responses: `s1 = k - x1*c`, `s2 = k - x2*c`
- Verification: `s1*G + s2*H + c*y == A`

### ElGamal
Validates homomorphic encryption with zero-knowledge proofs.

**Protocol**: Encrypt message `m` with randomness `r`
- Ciphertext: `L = m*G + r*H`, `R = r*G`
- Prove correctness with Schnorr proof on both components
- Verification ensures encrypted value is correct without revealing `m`

## Validation Methodology

For each test vector:

1. **Load inputs** from JSON
2. **Execute operation** in Swift with same inputs
3. **Compare outputs** byte-for-byte with expected values
4. **Verify proof equations** (for Schnorr protocols)

All comparisons use exact BigInt equality - no approximation or tolerance.

## Test Results

Current validation status:

| Test Suite | Vectors | Status |
|------------|---------|--------|
| Point Arithmetic | 7 | ✅ All Pass |
| POE Protocol | 3 | ✅ All Pass |
| POE2 Protocol | 3 | ✅ All Pass |
| ElGamal Protocol | 3 | ✅ All Pass |
| **Total** | **16** | **✅ 16/16** |

Additionally, the full test suite validates:
- All 6 provers (Fund, Audit, Rollover, Withdraw, Ragequit, Transfer)
- 144 total tests passing
- Complete parity with TypeScript reference implementation

## Regenerating Test Vectors

If you need to regenerate test vectors (e.g., after protocol changes):

1. Ensure TypeScript development environment is set up
2. Navigate to generator:
   ```bash
   cd typescript-reference
   ```

3. Run generator:
   ```bash
   npx tsx comprehensive-vectors.ts > ../test-vectors/comprehensive-test-vectors.json
   ```

4. Validate in Swift:
   ```bash
   cd packages/tongo
   swift test --filter TestVectorValidationTests
   ```

**Note**: The TypeScript `comprehensive-vectors.ts` script is kept in `typescript-reference/` which is excluded from the public repository. This is intentional as it requires the full TypeScript development setup.

## Contributing

When adding new cryptographic operations:

1. Add test cases to the generator script
2. Regenerate test vectors
3. Add corresponding Swift validation test
4. Ensure all tests pass before committing

## License

Apache 2.0 (same as Ghost project)
