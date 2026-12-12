# math_decimal — Slice 2 Hardening Ledger

Package: `packages/math_decimal` (pkg-math-209)
Concept: `math_math_decimal`

Scope: Slice 2 hardening for edge cases, malformed inputs, specification
compliance, and deterministic stress testing. All existing public APIs,
documented valid-input behavior, and the original 52-test `.rb` suite are
preserved. The package remains pure Redblue with no FFI, native shims,
external processes, placeholders, or TODOs.

## Canonical `.rbl` entry

- `src/math_decimal.rbl` is the canonical package entry; `package.json` and
  `rb.toml` now point `main`/`entry` at it.
- `src/math_decimal.rb` is preserved as a byte-for-byte mirror for existing
  callers and existing `.rb` tests.
- `modules/math_decimal.rbl` resolves to the canonical source, and
  `modules/math_decimal.rb` resolves to the mirror.
- The original `tests/math_decimal_test.rb` is preserved unchanged. A `.rbl`
  mirror of its 52 tests was added for the canonical toolchain.

## Source changes (`src/math_decimal.rbl`, mirrored to `src/math_decimal.rb`)

- Added `_md_is_digits()` and `_md_require_digits()`. The exported big-integer
  helpers now reject non-text values, empty strings, and strings containing
  non-digit characters through the package error path instead of failing in
  an arithmetic loop or silently truncating input.
- `_md_big_divmod()` now normalizes and validates both operands and rejects a
  zero divisor before entering the subtraction loop. Previously a direct call
  such as `_md_big_divmod("10", "0")` could exhaust the VM step budget.
- `_md_big_subtract()` rejects a minuend smaller than the subtrahend instead of
  returning a wrapped digit string. Internal callers always subtract a larger
  or equal value, so valid division and rounding results are unchanged.
- `_md_big_multiply_single()` validates that the multiplier is a whole number
  from 0 to 9 and validates the multiplicand digits.
- `_md_big_add()`, `_md_big_multiply()`, and `_md_big_compare()` validate their
  digit-string operands.
- `_md_zeros()` requires a non-negative whole number count, and `_md_pow10()`
  routes its precision through `_md_require_scale()`.
- `_md_leading_zero_strip()` now validates that its argument is a non-empty
  digit string, and `_md_digit_value()` only accepts a single ASCII digit.
  Malformed direct calls raise through the package error path or return
  `nothing` instead of indexing multi-character text or empty input.
- `_md_make()` now accepts either a number or a decimal coefficient and
  normalizes it through `decimal.from_number()` / `decimal.to_text()`. This
  fixes zero-numerator division and zero-product scale-overflow construction,
  which previously passed a bare number to `decimal.to_text()`.
- No public function names, signatures, return shapes, canonical-form rules,
  scale limits, rounding rules, or documented error semantics were removed or
  changed. Valid inputs continue to produce identical results.

## Tests

Existing suite preserved:

- `tests/math_decimal_test.rb` — original 52 tests unchanged.
- `tests/math_decimal_test.rbl` — 52-test canonical mirror.

New Slice 2 suites (75 tests total):

- `tests/math_decimal_slice2_edge_test.rbl` — 14 tests covering canonical and
  boundary spellings, common whitespace shells, 100-zero leading budgets,
  decimal and number inputs, every accepted record shape plus documented
  precedence, explicit-scale rounding, scale-preserving addition/subtraction/
  multiplication, division at every supported precision, formatting
  padding/truncation/rounding/carry, rescale/round agreement, comparison and
  zero predicates, negate/abs, and 1000 maximum-scale additions.
- `tests/math_decimal_slice2_malformed_test.rbl` — 12 tests covering 43
  malformed text forms, Unicode digits and signs, unsupported top-level values,
  malformed coefficient/scale/value/text/fixed records, both operand positions
  for every binary operation, every zero-divisor representation, malformed
  unary and formatting inputs, all invalid place shapes and bounds, direct
  big-integer helper guards, valid helper results, and recovery after a failed
  call.
- `tests/math_decimal_slice2_spec_compliance_test.rbl` — 8 tests using frozen
  exact decimal vectors: drift-free binary addition, large exact values,
  half-away-from-zero rounding with `ROUND_HALF_UP` references, division
  precision vectors, 18/19-place limits, 39/40-digit boundaries, canonical
  text/fixed representation, and equivalence across every accepted input shape.
- `tests/math_decimal_slice2_stress_test.rbl` — 8 deterministic tests covering
  1000 cent additions plus 1000 cent subtractions, a 300-iteration Park–Miller
  mixed-sign identity sweep, 200 distributive-multiplication triples, 150
  self-divisions, parse/format round trips across all 19 scales, a dense
  comparison antisymmetry/transitivity grid, 300 zero/one identity cases, and
  50 large-value multiply/divide cycles.
- `tests/math_decimal_slice2_adversarial_test.rbl` — 8 tests covering canonical
  coefficient text spellings, whitespace-trimmed record fields, low-precision
  half-away-from-zero division, very large integer division, multiply-by-one at
  every scale, huge-integer formatting, maximum-scale cancellation to signed
  zero, and rejection of non-integer coefficients/bad scales.
- `tests/math_decimal_slice2_extra_hardening_test.rbl` — 5 tests covering
  signed/unsigned zero parsing, sign normalisation and padding through
  format/rescale, scale and sign rules on edge operands, mixed canonical record
  forms for compare/parse, and invalid coefficient/scale rejection.
- `tests/math_decimal_slice2_hardening_test.rbl` — 5 tests covering whole-integer
  coefficient text, accepted coefficient integer/signed-zero forms,
  `div_decimal` default precision and sign/scale combinations, formatting
  padding/truncation, and malformed-input rejection for rescale/compare.
- `tests/math_decimal_slice2_gap_test.rbl` — 5 tests covering zero-count helper
  inputs (including all-zero strings), precision-helper contracts, scale-overflow
  multiplication with exact trailing zeros, decimal-input canonical form versus
  explicit record scale, and recovery after rejected helper arguments.
- `tests/math_decimal_slice2_deep_edge_test.rbl` — 10 tests covering exact
  single-digit/zero-strip helper contracts, 39-significant-digit values with
  18-place fractions, large signed formatting and rounding carries, full-width
  addition/subtraction carries, exact and repeating division vectors,
  maximum-scale multiplication trimming, idempotent rescale/round across every
  supported scale, comparison versus subtraction signs on mixed scales, and
  recovery after repeated rejected calls.

## Verification

- `bash ops-core/verify.sh math_decimal target-repo` (run from the ops
  workspace root): exit 0, `[PASS] Package 'math_decimal' passed delta
  verification (11 test file(s))`.
- Canonical `.rbl` suites: 52/52, 14/14, 12/12, 10/10, 8/8, 8/8, 8/8, 5/5,
  5/5, and 5/5 passing.
- Backward-compatible `.rb` suite: 52/52 passing.
- The Slice 2 gap suite's trailing-zero helper vector was corrected from `0`
  to `1` for `"120"`, matching the helper's documented trailing-zero contract;
  no production behaviour was changed.
- `rb lint` passes for the canonical source, the `.rb` mirror, and every `.rbl`
  test suite.
- `rb format --check` passes for the canonical source and the four new Slice 2
  suites.
- No `[BLOCKED_BY_CORE]` condition was encountered.

## Attribution

Fixed-point parsing, scale-preserving arithmetic, and half-away-from-zero
formatting semantics follow the Rust `rust_decimal` crate (MIT),
https://github.com/paupino/rust-decimal, and Go's `shopspring/decimal` package
(MIT), https://github.com/shopspring/decimal. Specification vectors were
cross-checked with Python's `decimal` module using `ROUND_HALF_UP`. This
package is an original pure Redblue implementation with no copied upstream
source, no C/Rust shims, and no FFI.

# math_decimal — Slice 3 Hardening Ledger

Package: `packages/math_decimal` (pkg-math-219)
Concept: `math_math_decimal`

Scope: Slice 3 hardening for edge cases, malformed inputs, specification
compliance, and deterministic stress. All Slice 1 and Slice 2 public APIs,
source files, and test files are preserved unchanged. The package remains pure
Redblue with no C/Rust FFI, native shims, external processes, placeholders, or
TODOs.

## Source review

No source change was required. The existing parsing grammar, record
precedence, signed-zero normalization, scale and significant-digit guards,
division rounding, and big-integer helpers were re-audited against a wider
Slice 3 payload matrix and independently generated decimal vectors. The
canonical `src/math_decimal.rbl` and its byte-for-byte `src/math_decimal.rb`
mirror are untouched, so every earlier caller and test sees the same API and
results.

The audit included differential checks of 707 ordinary and 1199
high-significance addition, subtraction, multiplication, division, formatting,
rescale, negate, and abs cases against Python's `decimal` module using
`ROUND_HALF_UP`; all results matched. Value-plus-scale record construction,
accepted/rejected grammar forms, and the public big-integer helpers were also
checked before adding the frozen regression suites below.

## New Slice 3 suites (45 tests)

- `tests/math_decimal_slice3_edge_test.rbl` — 11 tests covering accepted text
  spellings and surrounding whitespace, 500-zero leading budgets, an extended
  malformed-text matrix, record precedence and coefficient aliases, signed-zero
  normalization through every entry point, maximum-scale boundaries, zero
  multiplication overflow, canonical versus fixed representation, safe-number
  versus decimal coefficients, input-shape equivalence, and value-record
  half-away-from-zero rounding.
- `tests/math_decimal_slice3_malformed_test.rbl` — 10 tests covering
  unsupported payloads on every public entry point, both operand slots of every
  binary operation, invalid precision shapes, every zero-divisor spelling,
  39/40-digit result overflow, malformed and conflicting records, direct helper
  argument guards, and 100 interleaved failure/recovery cycles.
- `tests/math_decimal_slice3_spec_compliance_test.rbl` — 9 tests covering
  frozen addition, subtraction, multiplication, division, formatting, and
  rounding vectors; rescale/round/format agreement across all 19 scales;
  comparison and zero predicates; equivalence across every accepted input
  shape; and scale/significant-digit boundaries.
- `tests/math_decimal_slice3_stress_test.rbl` — 6 deterministic tests covering
  two thousand cent updates in both directions, seeded addition/subtraction
  identities across scales, seeded multiplication commutativity/associativity/
  distributivity, a full denominator and precision division grid, seeded
  parse/format round trips across all scales, and big-integer division and
  subtraction identities.
- `tests/math_decimal_slice3_adversarial_test.rbl` — 5 tests covering
  conflicting record-field precedence, padded `text`/`fixed` record fields,
  multiplication by one with maximum-scale trailing-zero trimming, large exact
  division and formatting, and maximum-scale cancellation without residue.
- `tests/math_decimal_slice3_differential_test.rbl` — 4 tests using independent
  Python `decimal` vectors for multiplication overflow trimming, 37-38
  significant-digit addition/subtraction/division, large-value formatting,
  signed normalization, and recovery after rejected operations.

## Verification (Slice 3)

- `bash ops-core/verify.sh math_decimal target-repo` (run from the ops
  workspace root): exit 0,
  `[PASS] Package 'math_decimal' passed delta verification (17 test file(s))`.
- Test totals: 224/224 passing across the original 52-test `.rb` suite, its
  canonical 52-test `.rbl` mirror, the preserved 75-test Slice 2 suites, and
  the 45 new Slice 3 tests.
- `rb lint` on the canonical source, the `.rb` mirror, and all six new Slice 3
  suites: exit 0.
- `rb format --check` on the canonical source, the `.rb` mirror, and all six
  new Slice 3 suites: exit 0.
- No `[BLOCKED_BY_CORE]` condition was encountered.

## Attribution (Slice 3)

Fixed-point parsing, scale-preserving arithmetic, and half-away-from-zero
formatting semantics continue to follow the Rust `rust_decimal` crate (MIT),
https://github.com/paupino/rust-decimal, and Go's `shopspring/decimal` package
(MIT), https://github.com/shopspring/decimal. Slice 3 reference values were
independently generated with Python's `decimal` module using `ROUND_HALF_UP`.
This package remains an original pure Redblue implementation with no copied
upstream source, no C/Rust shims, and no FFI.

# math_decimal — Slice 2 Hardening Round 2 (auto-remediation)

Package: `packages/math_decimal` (pkg-math-209)
Concept: `math_math_decimal`

Scope: re-verify the existing Slice 1–3 implementation with
`ops-core/verify.sh`, add only non-destructive large-coefficient coverage, and
confirm that no blocker remains. No production source, existing test, public
API, manifest entry, or attribution was removed or changed.

## Source review

No source change was required. The existing source already validates malformed
records and helper arguments, rejects scale/precision overflow, rounds division
and formatting half away from zero, and preserves scale for addition,
subtraction, and multiplication. A fresh differential sweep of 553 generated
addition, subtraction, multiplication, division, formatting, and rescale cases
with coefficients up to 34 digits matched Python's `decimal` module with
`ROUND_HALF_UP`; the sweep found no package defect. Operands were supplied as
text coefficients so the Redblue numeric-literal safe-integer limit could not
mask package behaviour.

## Added test suite

- `tests/math_decimal_slice2_large_coefficient_test.rbl` — 6 tests with 73
  frozen large-coefficient expectations: exact 20–30 digit addition/subtraction,
  multiplication including maximum-scale trailing-zero trimming, division
  rounding at 0/1/2/4/18 places, format/rescale padding and rounding carries,
  oversized-coefficient rejection, and recovery after a rejected overflow.
  Vectors were generated independently with Python `decimal`/`ROUND_HALF_UP`
  and use text coefficients to avoid IEEE-754 literal loss above 2^53.

## Verification

- `bash ops-core/verify.sh math_decimal target-repo` (from the ops workspace
  root): exit 0, `[PASS] Package 'math_decimal' passed delta verification
  (19 test file(s))`.
- `rb test tests/math_decimal_slice2_large_coefficient_test.rbl`: 6/6 passing.
- `rb lint` and `rb format --check` on the new suite: exit 0.
- No `[BLOCKED_BY_CORE]` condition was encountered.

# math_decimal — Slice 2 Hardening Round 3 (auto-remediation)

Package: `packages/math_decimal` (pkg-math-209)
Concept: `math_math_decimal`

Scope: continue the non-destructive Slice 2 edge-case and failure-path
hardening. Every existing source file, public API, test file, manifest entry,
and attribution is preserved. The package remains pure Redblue with no C/Rust
FFI, native shims, external processes, placeholders, or TODOs.

## Source changes

- Added `_md_rescale_record()`, a coefficient-digit rescale path shared by
  `rescale_decimal()`, `round_decimal()`, and `{value: decimal, scale: N}`
  record construction. It pads or rounds the signed coefficient directly with
  the existing validated big-integer helpers instead of multiplying the decimal
  value by a power of ten.
- Increasing the scale now appends exact zeros to the coefficient text, so a
  representable fixed-scale result does not depend on an intermediate decimal
  multiplication. Reducing the scale divides the coefficient digits and rounds
  the remainder half away from zero, preserving negative sign and normalizing
  signed zero.
- Padding that would require a coefficient above the host decimal's signed
  128-bit range raises the package's catchable overflow error, and
  `parse_decimal({value: ..., scale: ...})` continues to return `nothing` for
  that unrepresentable record. Valid results and error semantics are otherwise
  unchanged.
- `src/math_decimal.rb` remains a byte-for-byte mirror of the canonical
  `src/math_decimal.rbl`.

## Added test suite

- `tests/math_decimal_slice2_rescale_boundary_test.rbl` — 6 tests with frozen
  Python `decimal`/`ROUND_HALF_UP` vectors covering exact large-coefficient
  scale padding, canonical versus fixed text, negative values, coefficient and
  value-plus-scale record forms, half-away-from-zero reduction, the signed
  128-bit coefficient boundary, agreement between `rescale_decimal` and
  `format_decimal` across all 19 target scales, idempotent rescaling, rejected
  padding overflow, and recovery after rejection.

## Verification

- `bash ops-core/verify.sh math_decimal target-repo` (from the ops workspace
  root): exit 0, `[PASS] Package 'math_decimal' passed delta verification
  (20 test file(s))`.
- `rb test tests/math_decimal_slice2_rescale_boundary_test.rbl`: 6/6 passing.
- `rb lint` and `rb format --check` on the canonical source, the `.rb` mirror,
  and the new suite: exit 0.
- No `[BLOCKED_BY_CORE]` condition was encountered.

# math_decimal — Slice 2 Hardening Round 4 (final edge coverage)

Package: `packages/math_decimal` (pkg-math-209)
Concept: `math_math_decimal`

Scope: final non-destructive Slice 2 hardening pass over the signed 128-bit
decimal boundary, maximum-precision carry/rounding, extended malformed input,
record precedence, and deterministic long-running update/recovery loops. All
existing source files, public APIs, tests, manifests, and attribution are
preserved. The package remains pure Redblue with no C/Rust FFI, native shims,
external processes, placeholders, or TODOs.

## Source review

No production source change was required. The existing implementation already
normalizes signed zero, validates malformed text/records and helper arguments,
rejects scale/precision and signed 128-bit coefficient overflow, rounds half
away from zero, preserves fixed-point scale, and recovers cleanly after a
rejected call. Boundary probes confirmed that `170141183460469231731687303715884105727`
and `-170141183460469231731687303715884105728` parse and round-trip exactly,
while the next integer, 39 nines, 40-digit values, and overflow-producing
arithmetic/formatting paths are rejected through the documented error path.

## Added test suite

- `tests/math_decimal_slice2_final_edge_test.rbl` — 11 tests covering the
  signed 128-bit maximum/minimum parse and arithmetic boundary, overflow
  rejection for addition/subtraction/multiplication/rescale/abs/negate,
  maximum-scale carry cascades for formatting and rescaling, half-away-from-zero
  division across signs, an extended malformed-text corpus (exponents,
  separators, non-breaking-space interiors, fullwidth/Arabic-Indic digits,
  Unicode minus), surrounding whitespace and large leading-zero budgets,
  equivalent and
  conflicting record shapes, malformed record rejection, 1000 exact increments
  plus 1000 decrements, 100 interleaved failure/recovery cycles, and direct
  big-integer helper guards.

## Verification

- `bash ops-core/verify.sh math_decimal target-repo` (from the ops workspace
  root): exit 0, `[PASS] Package 'math_decimal' passed delta verification
  (21 test file(s))`.
- `rb test tests/math_decimal_slice2_final_edge_test.rbl`: 11/11 passing.
- `rb lint` and `rb format --check` on the new suite: exit 0.
- No `[BLOCKED_BY_CORE]` condition was encountered.

# math_decimal — Slice 3 Final Hardening (auto-remediation)

Package: `packages/math_decimal` (pkg-math-219)
Concept: `math_math_decimal`

Scope: re-verify the existing Slice 1–3 implementation with
`ops-core/verify.sh` and add only non-destructive final edge coverage. No
production source, existing test, public API, manifest entry, or attribution
was removed or changed. The package remains pure Redblue with no C/Rust FFI,
native shims, external processes, placeholders, or TODOs.

## Source review

No source change was required. The existing parser, arithmetic, formatting,
record handling, rounding, and error paths already cover the Slice 3
requirements. The new suite pins additional half-away-from-zero tie vectors,
signed-zero normalization, scale preservation, record spellings, malformed
precision arguments, zero-divisor spellings, and long mixed-sign update loops.

## Added test suite

- `tests/math_decimal_slice3_final_hardening_test.rbl` — 6 tests covering
  division ties at multiple precisions and signs, rescale/round/format tie
  agreement, arithmetic scale preservation with trailing zeros, value-plus-scale
  record spellings, invalid precision shapes for rescale/division, every
  zero-divisor spelling, and 500/250/50-iteration mixed-sign update loops.

## Verification

- `bash ops-core/verify.sh math_decimal target-repo` (from the ops workspace
  root): exit 0, `[PASS] Package 'math_decimal' passed delta verification
  (22 test file(s))`.
- `rb test tests/math_decimal_slice3_final_hardening_test.rbl`: 6/6 passing.
- `rb lint` and `rb format --check` on the new suite: exit 0.
- No `[BLOCKED_BY_CORE]` condition was encountered.
