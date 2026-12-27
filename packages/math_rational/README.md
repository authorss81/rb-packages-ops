# math_rational

Pure Redblue rational number arithmetic. The package reduces fractions to a
canonical form, adds, subtracts, multiplies, divides, and compares them, and
provides integer `gcd` and `lcm` helpers. It contains no FFI, C shim, or host
dependency.

Concept id: `math_math_rational`

## Install and import

The canonical entry point is `src/math_rational.rbl`; a byte-for-byte `.rb`
mirror remains at `src/math_rational.rb` for existing callers. Importable
mirrors live under `modules/math_rational.rbl` and `modules/math_rational.rb`.

```redblue
import math_rational to R

set half to R.new(1, 2)
```

## Representation

A rational value is a record with `numerator` and `denominator` fields. Every
public function also accepts:

- a two-element list `[numerator, denominator]`,
- a short record `{num, den}`,
- or a whole number, treated as `number / 1`.

Every returned rational is canonical: the denominator is positive, the
fraction is fully reduced, zero is `0 / 1`, and the sign lives on the
numerator.

## Supported numeric range

Redblue numbers are IEEE-754 doubles, so the exactly representable whole
numbers range from `-9007199254740991` to `9007199254740991` (`2^53 - 1`).
Every numerator and denominator passed to this package must fall inside that
range. Addition, subtraction, and comparison use limb big-integer arithmetic
for their intermediate products, so an intermediate numerator or shared
denominator may exceed the safe range as long as the final reduced result
still fits. Multiplication and division reduce their operands before
multiplying, then check the reduced numerator and denominator directly; any
operation whose final reduced part would leave the safe range raises a Redblue
runtime error instead of returning a silently corrupted rational. Large
fractions whose products still fit, such as
`rational_add([1, 1000003], [1, 1000033])`, remain exact.

```redblue
set value to R.rational_reduce(6, 8)
expect value.numerator to be 3
expect value.denominator to be 4
```

## API

### `gcd(first, second)`

Returns the non-negative greatest common divisor of two whole numbers. Signs
are ignored, `gcd(0, 0)` is `0`, and coprime inputs return `1`.

```redblue
expect R.gcd(48, 18) to be 6
expect R.gcd(-12, 18) to be 6
expect R.gcd(0, 5) to be 5
```

### `lcm(first, second)`

Returns the non-negative least common multiple of two whole numbers. Either
zero input yields `0`, and signs are ignored.

```redblue
expect R.lcm(4, 6) to be 12
expect R.lcm(-4, 6) to be 12
expect R.lcm(0, 5) to be 0
```

### `new(numerator, denominator)`

Builds a canonical rational and rejects a zero denominator.

```redblue
set value to R.new(6, 8)
expect value.numerator to be 3
expect value.denominator to be 4
```

### `rational_reduce(value, denominator)`

Reduces a rational value. It can be called with one argument (a record, list,
or whole number) or with two arguments `(numerator, denominator)`.

```redblue
set a to R.rational_reduce({numerator: 18, denominator: 24})
set b to R.rational_reduce(18, 24)
set c to R.rational_reduce([18, 24])
expect a.numerator to be b.numerator
expect b.denominator to be c.denominator
```

### `rational_add(first, second)`

Adds two rational values and reduces the result.

```redblue
set value to R.rational_add({numerator: 1, denominator: 2}, {numerator: 1, denominator: 3})
expect value.numerator to be 5
expect value.denominator to be 6
```

### `rational_compare(first, second)`

Returns `-1` when the first value is smaller, `0` when the values are equal,
and `1` when the first value is larger. Denominators are normalised before
comparison, so negative input denominators are safe. Equal values, differing
signs, and equal denominators are handled directly; unequal values are
compared with limb cross-multiplication, so large in-range fractions never
overflow the comparison.

```redblue
expect R.rational_compare({numerator: 1, denominator: 3}, {numerator: 1, denominator: 2}) to be -1
expect R.rational_compare([1, 2], {num: 2, den: 4}) to be 0
expect R.rational_compare({numerator: 3, denominator: 4}, {numerator: 2, denominator: 3}) to be 1
```

## Additional helpers

- `rational_sub(first, second)` subtracts and reduces.
- `rational_mul(first, second)` multiplies and reduces.
- `rational_div(first, second)` divides and reduces; division by zero raises.
- `rational_equal(first, second)` returns `yes` or `no`. It compares the
  canonical parts directly, so equality never overflows on large inputs.
- `rational_numerator(value)` and `rational_denominator(value)` return the
  canonical parts.
- `rational_to_number(value)` converts a rational to a decimal number.
- `rational_is_integer(value)` reports whether the denominator is `1`.
- `rational_is_zero(value)` reports whether the value is `0 / 1`.
- `rational_negate(value)` flips the sign of the numerator.
- `rational_abs(value)` returns the non-negative magnitude.
- `rational_reciprocal(value)` swaps numerator and denominator; zero raises.
- `rational_pow(value, exponent)` raises a rational to a whole-number power.
  Negative exponents take the reciprocal first, and `0 ** 0` is `1`.
- `rational_min(first, second)` and `rational_max(first, second)` return the
  smaller or larger canonical value.
- `rational_floor(value)`, `rational_ceil(value)`, and `rational_trunc(value)`
  return whole numbers, rounding toward negative infinity, positive infinity,
  and zero respectively.
- `rational_to_text(value)` returns the canonical spelling, such as `"3/4"`,
  `"-3/4"`, or `"7"`.

```redblue
expect R.rational_abs([-3, 4]).numerator to be 3
expect R.rational_reciprocal([3, 4]).numerator to be 4
expect R.rational_pow([2, 3], 3).numerator to be 8
expect R.rational_floor([-7, 3]) to be -3
expect R.rational_to_text([6, -8]) to be "-3/4"
```

## Error behavior

A zero denominator, a non-finite value, a fractional numerator or denominator,
a number outside the safe integer range, a list whose length is not two, a
record missing either field, text input, `nothing`, division by zero, the
reciprocal of zero, zero raised to a negative power, a fractional or unsafe
exponent, or an arithmetic result that would exceed the safe integer range all
raise a Redblue runtime error. Tests exercise these cases with `try` / `catch`.
Internal limb helpers validate their divisor before use, so a direct call with
a fractional, unsafe, text, or zero divisor also fails cleanly.

## Attribution

The canonical-reduction, sign-normalisation, and comparison semantics follow
the battle-proven `num-rational` crate (MIT OR Apache-2.0),
https://github.com/rust-num/num-rational, and Python's standard-library
`fractions` module. This package is an original pure Redblue implementation
and contains no upstream source code.

## Tests

Run the package tests from this directory:

```bash
rb test tests/math_rational_test.rbl
rb test tests/math_rational_hardening_test.rbl
rb test tests/math_rational_edge_cases_test.rbl
rb test tests/math_rational_spec_compliance_test.rbl
rb test tests/math_rational_stress_test.rbl
rb test tests/math_rational_slice3_hardening_test.rbl
rb test tests/math_rational_slice3_extra_hardening_test.rbl
rb test tests/math_rational_slice3_boundary_regression_test.rbl
rb test tests/math_rational_slice3_differential_test.rbl
rb test tests/math_rational_slice3_robustness_test.rbl
rb test tests/math_rational_slice3_fuzz_regression_test.rbl
rb test tests/math_rational_slice3_helper_guard_test.rbl
rb test tests/math_rational_slice3_contract_guard_test.rbl
rb test tests/math_rational_slice3_dos_guard_test.rbl
rb test tests/math_rational_slice3_fail_contract_test.rbl
rb test tests/math_rational_slice3_final_edge_test.rbl
rb test tests/math_rational_slice3_gapfill_test.rbl
rb test tests/math_rational_slice3_limb_helper_hardening_test.rbl
rb test tests/math_rational_slice3_malformed_helper_values_test.rbl
rb test tests/math_rational_slice3_nonfinite_output_cap_test.rbl
rb test tests/math_rational_slice3_public_edge_matrix_test.rbl
rb test tests/math_rational_slice3_raw_helper_guard_test.rbl
rb test tests/math_rational_slice3_regap_matrix_test.rbl
rb test tests/math_rational_slice3_requeue_edge_test.rbl
rb test tests/math_rational_slice3_resumed_edge_test.rbl
rb test tests/math_rational_slice3_resumed_final_test.rbl
```

The original `.rb` suites remain runnable and unchanged. The Slice 3 suites
add canonical-form tables, specification vectors cross-checked against Python's
`fractions` module, malformed-input matrices for every public entry point,
safe-boundary cancellation cases, slow-path limb-fallback vectors,
deterministic arithmetic/identity sweeps, extended gcd/lcm and rounding
vectors, power vectors, and additional malformed-operation error paths. The
boundary regression suite pins exact cancellation and reduction at the safe
integer ceiling, confirms overflowing arithmetic raises instead of returning a
corrupted value, and checks power units, rounding, and numeric conversion at the
boundary. The differential suite replays deterministic add, subtract, multiply,
divide, compare, equality, min/max, rounding, gcd/lcm, and power vectors
cross-checked against Python's `fractions`, `math.gcd`, and `math.lcm`. The
robustness suite covers defensive helper validation, tie handling, canonical
field precedence, explicit-`nothing` reduce calls, exact-multiple rounding, and
whole-family zero representations. The fuzz-regression suite replays seeded
literals generated offline with Python's `fractions`; the helper-guard suite
pins the internal limb-validation paths; and the contract-guard suite pins
per-limb range/type validation, canonical limb round trips, safe-range
rejection, and unchanged exact public arithmetic.
