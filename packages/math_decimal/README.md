# math_decimal

Pure Redblue fixed-point decimal arithmetic. The package parses decimal text,
adds and multiplies values without binary floating-point drift, preserves a
fixed scale, and formats results with exact rounding. It contains no FFI, C
shim, native dependency, or host process.

Concept id: `math_math_decimal`

## Install and import

The canonical package entry is `src/math_decimal.rbl`. The original
`src/math_decimal.rb` is preserved as a byte-for-byte mirror, and the
importable `modules/` entries resolve to the same source.

```redblue
import math_decimal to D
```

## Representation

A decimal value is an ordinary record with these fields:

| Field | Kind | Meaning |
| :--- | :--- | :--- |
| `coefficient` | number or decimal | Signed scaled integer, for example `12345` for `123.45` |
| `units` / `mantissa` | number or decimal | Aliases for `coefficient` |
| `scale` | number | Number of fractional digits |
| `value` | decimal | The exact numeric value |
| `text` | text | Canonical text with trailing zeros removed |
| `fixed` | text | Text with exactly `scale` fractional digits |
| `sign` | number | `-1`, `0`, or `1` |

`coefficient` is a Redblue number while it fits the safe integer range and a
built-in decimal value when it is larger, so values beyond the safe integer
range stay exact as long as they fit the host decimal: at most 18 fractional
places and roughly 39 significant digits.

## API

### `parse_decimal(value)`

Parses decimal text into a decimal record. Text may contain an optional sign,
digits, and at most one decimal point. Leading zeros, trailing zeros, `.5`,
`5.`, and surrounding whitespace are accepted. Exponents, separators, and other
characters are rejected. Invalid input, more than 18 fractional digits, or a
value that exceeds the host decimal range returns `nothing`.

The function also accepts a Redblue number, a built-in decimal value, or an
existing decimal record. Records may use `coefficient`/`scale`, `units`,
`mantissa`, `value`, `text`, or `fixed` fields.

```redblue
set price to D.parse_decimal("00123.4500")
expect price.coefficient to be 1234500
expect price.scale to be 4
expect price.text to be "123.45"
expect price.fixed to be "123.4500"

expect D.parse_decimal(".5").text to be "0.5"
expect D.parse_decimal("-0.0050").fixed to be "-0.0050"
expect D.parse_decimal("1.2.3") to be nothing
expect D.parse_decimal("1e3") to be nothing
```

### `add_decimal(first, second)`

Adds two decimal values exactly. The result uses the larger operand scale, so
`1.20 + 2.3` keeps two fractional digits. Operand and result scales are limited
to 18 fractional places.

```redblue
set sum to D.add_decimal("1.20", "2.3")
expect sum.text to be "3.5"
expect sum.fixed to be "3.50"

expect D.add_decimal("0.1", "0.2").text to be "0.3"
expect D.add_decimal("99999999999999999999.99", "0.01").text to be "100000000000000000000"
```

### `sub_decimal(first, second)`

Subtracts the second value from the first, using the larger operand scale.

```redblue
expect D.sub_decimal("5.50", "2.25").text to be "3.25"
expect D.sub_decimal("0.1", "0.2").text to be "-0.1"
```

### `mul_decimal(first, second)`

Multiplies two decimal values exactly. The result scale is the sum of the
operand scales. A result that needs more than 18 fractional places raises a
catchable error instead of losing digits.

```redblue
set product to D.mul_decimal("1.20", "2.30")
expect product.text to be "2.76"
expect product.fixed to be "2.7600"
expect product.scale to be 4

expect D.mul_decimal("999999999999.99", "999999999999.99").text to be "999999999999980000000000.0001"
```

### `div_decimal(first, second, places)`

Divides two decimal values. When `places` is omitted the result uses exactly
18 fractional digits; when it is supplied the result uses exactly that scale.
`places` must be a whole number from 0 to 18. A larger requested precision
raises a catchable error instead of zero-padding unsupported digits. Division
by zero raises an error.

```redblue
expect D.format_decimal(D.div_decimal("1", "4"), 2) to be "0.25"
expect D.format_decimal(D.div_decimal("1", "3"), 4) to be "0.3333"
expect D.format_decimal(D.div_decimal("2", "3"), 4) to be "0.6667"
expect D.div_decimal("1", "3").fixed to be "0.333333333333333333"
```

### `format_decimal(value, places)`

With no `places` argument, returns canonical text with trailing zeros removed.
With `places`, returns exactly that many fractional digits, padding with zeros
or rounding half away from zero. Negative zero is normalised to zero.

```redblue
expect D.format_decimal(D.parse_decimal("123.4500")) to be "123.45"
expect D.format_decimal(D.parse_decimal("123.45"), 4) to be "123.4500"
expect D.format_decimal(D.parse_decimal("2.5"), 0) to be "3"
expect D.format_decimal(D.parse_decimal("-2.5"), 0) to be "-3"
expect D.format_decimal(D.parse_decimal("1.005"), 2) to be "1.01"
expect D.format_decimal(D.parse_decimal("-0.004"), 2) to be "0.00"
expect D.format_decimal(D.parse_decimal("999.995"), 2) to be "1000.00"
```

### Additional helpers

| Function | Result |
| :--- | :--- |
| `negate_decimal(value)` | Value with the opposite sign, preserving scale |
| `abs_decimal(value)` | Absolute value, preserving scale |
| `rescale_decimal(value, places)` | Value rounded to the requested scale (0 to 18) |
| `round_decimal(value, places)` | Alias for `rescale_decimal` |
| `compare_decimal(first, second)` | `-1`, `0`, or `1` |
| `is_zero_decimal(value)` | `yes` when the value is exactly zero |

```redblue
expect D.negate_decimal("1.20").fixed to be "-1.20"
expect D.rescale_decimal("1.236", 2).text to be "1.24"
expect D.compare_decimal("1.2", "1.20") to be 0
expect D.is_zero_decimal("-0.00") to be yes
```

## Behaviour and edge cases

- Addition aligns scales exactly; multiplication sums scales.
- Arithmetic is exact for values far beyond the IEEE-754 safe integer range,
  up to the host decimal's roughly 39 significant digits.
- `0.1 + 0.2` is exactly `0.3`; no binary drift is introduced.
- Rounding uses half away from zero, matching financial and fixed-point
  conventions.
- A malformed value passed to an arithmetic or formatting function raises a
  catchable runtime error. `parse_decimal` returns `nothing` instead.
- Scales are whole numbers from `0` to `18`. Text or records with more
  fractional places are rejected, and operations whose result would exceed the
  limit raise a catchable error rather than silently truncating.
- Values with more than roughly 39 significant digits are outside the host
  decimal range: parsing returns `nothing` and arithmetic raises.
- Signed zero is accepted and always formats as zero.
- Zero numerators divide cleanly to a scaled zero; every zero divisor raises,
  including `-0`, signed-zero decimal records, and text such as `"0.000"`.
- The exported big-integer helpers validate digit strings, reject negative
  subtraction, reject non-digit multipliers, and reject zero divisors instead
  of looping or returning truncated text.
- The internal record constructor requires a whole-number coefficient; a
  fractional coefficient or an out-of-range scale raises a catchable error
  rather than producing an inconsistent record.

## Tests

Run from the package directory:

```bash
rb test tests/math_decimal_test.rbl
```

The original `.rb` suite remains runnable and is mirrored by
`tests/math_decimal_test.rbl`. The Slice 2 suites add deterministic edge,
malformed-input, specification, and stress coverage:

- `tests/math_decimal_slice2_edge_test.rbl` — canonical spellings, whitespace,
  leading-zero budgets, record precedence, scale preservation, rounding and
  carry boundaries, signed zero, and maximum-scale additions.
- `tests/math_decimal_slice2_malformed_test.rbl` — malformed text, Unicode
  digits, unsupported top-level values, malformed coefficient/scale/value
  records, every arithmetic/unary/format error path, zero divisors, invalid
  place arguments, and big-integer helper guards.
- `tests/math_decimal_slice2_spec_compliance_test.rbl` — frozen exact decimal
  vectors for drift-free addition, large exact values, half-away-from-zero
  rounding, division precision, scale limits, significant-digit boundaries,
  canonical text, and representation equivalence.
- `tests/math_decimal_slice2_stress_test.rbl` — two thousand cent updates, a
  seeded Park–Miller sweep of addition/multiplication identities, distributive
  multiplication, self-division, round trips across all 19 scales, comparison
  antisymmetry/transitivity, zero/one identities, and large-value cycles.
- `tests/math_decimal_slice2_adversarial_test.rbl` — integer coefficient
  spellings with long zero runs, whitespace around `text`/`fixed` record fields,
  half-away-from-zero division at low precision, large-operand division,
  scale-preserving multiplication by one, huge integer formatting, maximum-scale
  cancellation, and internal construction guards.
- `tests/math_decimal_slice2_deep_edge_test.rbl` — exact digit/zero-strip helper
  contracts, 39-significant-digit values with 18-place fractions, large signed
  formatting carries, full-width addition/subtraction carries, exact and
  repeating division, maximum-scale multiplication trimming, idempotent
  rescaling across all 19 scales, mixed-scale comparison invariants, and
  recovery after repeated rejected calls.

The Slice 3 suites extend the same guarantees with wider accepted/rejected
grammar matrices, record precedence, signed-zero normalization, result-range
error paths, frozen reference vectors, and deterministic stress loops:

- `tests/math_decimal_slice3_edge_test.rbl` — accepted spellings, long
  leading-zero budgets, record precedence and coefficient aliases, signed-zero
  behavior, maximum-scale boundaries, canonical/fixed independence, safe-number
  versus decimal coefficients, input-shape equivalence, and value-record
  rounding.
- `tests/math_decimal_slice3_malformed_test.rbl` — unsupported payloads on
  every entry point, both operand slots, invalid precision shapes, every zero
  divisor spelling, 39/40-digit overflow, malformed and conflicting records,
  direct helper guards, and 100 failure/recovery cycles.
- `tests/math_decimal_slice3_spec_compliance_test.rbl` — frozen addition,
  subtraction, multiplication, division, formatting, and rounding vectors;
  rescale/round/format agreement across all scales; comparison and zero
  predicates; representation equivalence; and scale/significant-digit
  boundaries.
- `tests/math_decimal_slice3_stress_test.rbl` — two thousand cent updates in
  both directions, seeded addition/subtraction and multiplication identity
  sweeps, a full denominator/precision division grid, seeded parse/format round
  trips across all 19 scales, and big-integer division/subtraction identities.
- `tests/math_decimal_slice3_adversarial_test.rbl` — conflicting record-field
  precedence, padded `text`/`fixed` fields, multiplication by one with
  maximum-scale trimming, large exact division and formatting, and
  maximum-scale cancellation without residue.
- `tests/math_decimal_slice3_differential_test.rbl` — Python `decimal`
  differential vectors covering multiplication overflow trimming with exact
  trailing zeros, 37-38 significant-digit addition/subtraction/division,
  large-value formatting, signed result normalization, and failure recovery
  after rejected operations.

## Attribution

Fixed-point parsing, scale-preserving arithmetic, and half-away-from-zero
formatting semantics were informed by the Rust
[`rust_decimal`](https://github.com/paupino/rust-decimal) crate (MIT) and Go's
[`shopspring/decimal`](https://github.com/shopspring/decimal) package (MIT).
This is an original pure Redblue implementation built on the standard Redblue
decimal value; no upstream source code, C shims, or FFI are used.

## License

MIT
