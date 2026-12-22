# math_num_integer

Pure Redblue integer number theory. The package provides `gcd`, `lcm`,
`extended_gcd`, and `mod_inverse` together with the small helpers `gcd_lcm`
and `is_coprime`. It contains no FFI, C shim, or host dependency.

Concept id: `math_math_num_integer`

## Install and import

The package exposes the module `math_num_integer` from the canonical
`src/math_num_integer.rbl`. The legacy `src/math_num_integer.rb` entry is kept
as a byte-for-byte mirror, and both forms have importable copies under
`modules/`.

```redblue
import math_num_integer to N
```

## Supported numeric range

Redblue numbers are IEEE-754 doubles, so exactly representable whole numbers
range from `-9007199254740991` through `9007199254740991` (`2^53 - 1`). Every
input to this package must be a whole number inside that range. Fractional
numbers, text, `nothing`, and values outside the range raise a Redblue runtime
error instead of being silently rounded. Non-finite values are rejected by the
same finite-number guard even if a future runtime starts producing them from
arithmetic; division by zero still fails through Redblue's core error path.

`extended_gcd` keeps its Bezout coefficient products in exact `decimal`
arithmetic, so intermediate products may exceed the safe range while the final
coefficients still fit. `lcm` raises a runtime error when the final multiple
would exceed the safe range rather than returning a corrupted number.

## API

### `gcd(first, second)`

Returns the non-negative greatest common divisor of two whole numbers. Signs
are ignored, `gcd(0, 0)` is `0`, and coprime inputs return `1`.

```redblue
expect N.gcd(48, 18) to be 6
expect N.gcd(-12, 18) to be 6
expect N.gcd(0, 5) to be 5
```

### `lcm(first, second)`

Returns the non-negative least common multiple of two whole numbers. Either
zero input yields `0`, and signs are ignored. The result must fit in the safe
integer range.

```redblue
expect N.lcm(4, 6) to be 12
expect N.lcm(-4, 6) to be 12
expect N.lcm(0, 5) to be 0
```

### `extended_gcd(first, second)`

Returns a record with `gcd`, `x`, and `y` fields. The `gcd` field is
non-negative and the Bezout identity holds:

```redblue
set result to N.extended_gcd(240, 46)
expect result.gcd to be 2
expect result.x to be -9
expect result.y to be 47
expect result.x * 240 + result.y * 46 to be result.gcd
```

Zero inputs are handled consistently: `extended_gcd(0, 5)` reports
`{gcd: 5, x: 0, y: 1}` and `extended_gcd(5, 0)` reports
`{gcd: 5, x: 1, y: 0}`.

### `mod_inverse(value, modulus)`

Returns the canonical modular inverse of `value` modulo `modulus`, in the range
`0 <= inverse < modulus`. The modulus may be negative; its absolute value is
used. A modulus of `1` yields `0`. A zero modulus, or a value that is not
coprime with the modulus, raises a runtime error.

```redblue
expect N.mod_inverse(3, 11) to be 4
expect N.mod_inverse(10, 17) to be 12
expect N.mod_inverse(17, 3120) to be 2753
expect N.mod_inverse(-3, 11) to be 7
```

## Additional helpers

- `gcd_lcm(first, second)` returns a record with `gcd` and `lcm` fields.
- `is_coprime(first, second)` returns `yes` when the greatest common divisor
  is `1`, and `no` otherwise.

## Error behavior

Invalid numeric inputs raise through Redblue's normal `try` / `catch`
mechanism. The same applies to a zero modulus, a non-invertible value, and an
`lcm` result that cannot be represented exactly.

```redblue
set caught to no
try
    N.mod_inverse(6, 9)
catch problem
    set caught to yes
end
expect caught to be yes
```

## Attribution

The `gcd`, `lcm`, and `extended_gcd` semantics follow the battle-proven
`num-integer` crate (MIT OR Apache-2.0),
https://github.com/rust-num/num-integer, including its `ExtendedGcd` record
with `gcd`, `x`, and `y` fields. `mod_inverse` is the standard extended
Euclidean modular inverse. This package is an original pure Redblue
implementation and contains no upstream source code.

## Tests

Run the package tests from this directory:

```bash
rb test tests/math_num_integer_test.rbl
rb test tests/math_num_integer_hardening_test.rbl
rb test tests/math_num_integer_spec_test.rbl
rb test tests/math_num_integer_stress_test.rbl
rb test tests/math_num_integer_edge_test.rbl
rb test tests/math_num_integer_slice2_hardening_test.rbl
rb test tests/math_num_integer_slice2_extra_test.rbl
rb test tests/math_num_integer_slice2_compliance_test.rbl
rb test tests/math_num_integer_slice2_final_edge_test.rbl
rb test tests/math_num_integer_slice2_matrix_edge_test.rbl
rb test tests/math_num_integer_slice3_edge_test.rbl
rb test tests/math_num_integer_slice3_hardening_extra_test.rbl
rb test tests/math_num_integer_slice3_malformed_test.rbl
rb test tests/math_num_integer_slice3_spec_test.rbl
rb test tests/math_num_integer_slice3_stress_test.rbl
rb test tests/math_num_integer_slice3_adversarial_test.rbl
rb test tests/math_num_integer_slice3_contract_test.rbl
rb test tests/math_num_integer_slice3_final_hardening_test.rbl
rb test tests/math_num_integer_slice3_remediation_test.rbl
rb test tests/math_num_integer_slice3_hardening_gap_test.rbl
```

The Slice 2 compliance suite adds modulus-one and modulus-two inverse
semantics, unit and zero identities at the safe ceiling, extended-gcd unit and
zero orientations, exact near-ceiling Bezout reconstruction, safe-ceiling lcm
factor acceptance and overflow rejection, composite-modulus inverse references
with signed residues, malformed boundary and fractional rejection across every
entry point, and interleaved failure recovery.

The Slice 2 final-edge suite covers zero operands that still validate both
argument slots, ceiling zero/unit identities, negative-pair Bezout signs,
reduce-then-overflow lcm rejection with a large shared factor, and pinned
full-range and composite-modulus inverses with decimal-exact round trips.

The Slice 2 matrix-edge suite pins signed-zero identities across every entry
point, inverse-of-inverse round trips under signed moduli, the lcm overflow
matrix across both orders and sign combinations with clean recovery, signed
Bezout units at the safe ceiling, and zero/non-invertible modulus rejection.

The Slice 3 suites add safe-ceiling factorisation, power-of-two,
lcm accept/reject, negation-identity, modular-inverse range, malformed-payload,
error-recovery, Fibonacci-gcd, independent coefficient-vector, signed-grid,
composite-modulus, large deterministic stress, coprime ceiling-divisor
reassembly, aligned-multiple inverse rejection, residue normalisation,
shared high-power exactness, near-ceiling divisibility chains, composite-modulus
inverse round trips, and bounded triple-grid associativity coverage without
changing any public API or earlier assertion.

The Slice 3 final-hardening suite cross-checks `gcd_lcm`, `extended_gcd`,
`mod_inverse`, and failure recovery across zero/sign matrices, reduced
residues, and near-ceiling coprime pairs. The Slice 3 remediation suite pins
the consecutive safe-ceiling neighbours and the negative safe maximum,
including exact Bezout coefficients, inverse signs, identity lcm acceptance,
and both overflow rejection paths. The Slice 3 final edge hardening suite adds
whole-number float/negative-zero canonicalization, zero-argument invalid-second
validation, signed-modulus inverse round trips, lcm overflow boundaries, sign-
matrix Bezout checks, and deterministic stress with post-error recovery.

The original `tests/math_num_integer_test.rb` remains runnable and is mirrored
byte-for-byte by `tests/math_num_integer_test.rbl`.
