# math_rational — Slice 3 Hardening Ledger

Package: `packages/math_rational` (pkg-math-165)
Concept: `math_math_rational`

Scope: Slice 3 hardening for edge cases, malformed inputs, specification
compliance, and deterministic stress testing. All existing public APIs and all
existing tests are preserved. The original `.rb` suites remain runnable and are
mirrored byte-for-byte into canonical `.rbl` suites. The package stays pure
Redblue with no FFI, native shims, external processes, placeholders, or TODOs.

## Canonical `.rbl` entry

- `src/math_rational.rbl` is the canonical package entry; `package.json` and
  `rb.toml` now point `main`/`entry` at it.
- `src/math_rational.rb` is preserved as a byte-for-byte mirror for existing
  callers.
- `modules/math_rational.rbl` resolves to the canonical source, and
  `modules/math_rational.rb` is refreshed from the same source.
- The original `.rb` test files are preserved unchanged; `.rbl` mirrors were
  added so the canonical toolchain runs the same suites.

## Source changes

`src/math_rational.rb` (mirrored to `src/math_rational.rbl` and the modules
copies):

- Added `_mr_is_finite` and routed `_mr_require_whole` through it. Redblue
  already rejects NaN and infinity at the core boundary, but the package now
  applies the same explicit finite-number rule before whole-number and
  safe-range checks in one place. This matches the defensive pattern used by
  the hardened `math_prime_sieve` package. `_mr_is_finite` also rejects
  non-number values directly, so a hostile direct helper call returns `no`
  instead of reaching numeric subtraction.
- `_mr_udigits_divmod_by_number` now validates its divisor with
  `_mr_require_whole` before taking the absolute value. Internal callers only
  pass safe whole factors, but a direct helper call with a fractional, unsafe,
  text, or `nothing` divisor now fails cleanly instead of entering the limb
  division loop with a malformed divisor.
- `_mr_safe_mul`, `_mr_mul_fits`, and `_mr_add_fits` now validate both
  arguments with `_mr_require_whole` before any sign or magnitude probe.
  Internal callers already pass canonical safe parts; the change ensures a
  malformed direct helper call fails through the package's own error path
  instead of a generic comparison/subtraction failure. Valid inputs produce
  identical results.
- `_mr_udigits` now validates its value with `_mr_require_whole` before taking
  the absolute value, so a direct call with text, booleans, `nothing`, a
  decimal, or an out-of-range number raises the package error path instead of
  reaching the numeric loop with a malformed value. `_mr_udigits_trim` rejects
  non-list and empty limb vectors, and `_mr_limbs_to_number` rejects non-list
  and empty limb containers. Internal callers always pass canonical safe
  values, so valid arithmetic is unchanged.
- No public function names, signatures, return shapes, canonical-form rules,
  safe-range behavior, or documented error semantics were removed or changed.
  Valid inputs continue to produce identical results.

## Slice 3 review fixes

- Added `_mr_udigits_result_check`, an output-side companion to the 8-limb
  input cap. `_mr_udigits_multiply`, `_mr_udigits_multiply_raw`,
  `_mr_udigits_add`, `_mr_udigits_add_raw`, and `_mr_signed_add_limbs` now
  trim and reject any result wider than `MR_MAX_LIMBS` with a package-prefixed
  error instead of returning an oversized limb vector. Valid results,
  including exactly 8-limb boundary vectors, are unchanged and continue to
  round-trip through the guarded helpers.
- Added `tests/math_rational_slice3_nonfinite_output_cap_test.rbl` (6 tests):
  `_mr_is_finite` classification plus catchability of `1 / 0`, `0 / 0`, and
  negative-infinity expressions across every public entry point (both slots of
  every binary/unary entry and `rational_pow`), every exported limb helper,
  and both naive/checked 8-limb multiply and add overflow boundaries with
  guarded round-trip checks on accepted outputs. Redblue v0.16.1 still raises
  its catchable `Division by zero` before a NaN/infinity value can reach the
  package guard.

## Tests

Existing suites (preserved unchanged):

- `tests/math_rational_test.rb` — 108 tests, all passing.
- `tests/math_rational_hardening_test.rb` — 19 tests, all passing.
- `.rbl` mirrors of both suites — 108 and 19 tests, all passing.

New Slice 3 suites:

- `tests/math_rational_edge_cases_test.rbl` — 15 tests:
  - canonical reduction tables covering signed zero, both denominator signs,
    fully reduced boundary values, and the safe-integer ceiling;
  - every accepted input shape (record, short record, list, whole number) plus
    canonical-field precedence and extra record fields;
  - ten specification vectors cross-checked against Python's `fractions`
    module for add, subtract, multiply, divide, compare, floor, ceil, and
    truncate, including negative operands and safe-boundary values;
  - addition/subtraction cases whose denominator product exceeds the safe
    range but whose reduced result still fits, exercising the limb path;
  - malformed-operand matrices for every binary and unary public entry point
    using `nothing`, booleans, text, decimals, out-of-range values, wrong list
    lengths, missing fields, string components, zero denominators, and
    fractional denominators;
  - gcd/lcm boundary and overflow matrices, including `gcd(0, 0)`,
    `lcm(0, 0)`, signed safe extremes, and all sign combinations of overflow;
  - zero/one/negative/self identities for add, subtract, multiply, divide,
    negate, abs, reciprocal, and equality;
  - equivalence-class and total-order checks for comparison and equality;
  - sign/remainder tables for floor, ceil, and truncate through the safe
    boundary;
  - power cases for zero, one, negative, even, odd, and huge exponents plus
    rejection of zero bases with negative exponents, fractional exponents,
    unsafe exponents, text exponents, and overflowing results;
  - canonical `to_text` spellings and `to_number` values;
  - rejection of every zero representation for division and reciprocal;
  - direct helper validation, including fractional/unsafe/text/zero divisors
    and limb-subtraction underflow;
  - reduction idempotence and input immutability.
- `tests/math_rational_spec_compliance_test.rbl` — 8 specification and
  hostile-input tests:
  - literal vectors generated with Python's `fractions.Fraction` covering add,
    subtract, compare, floor, ceil, and truncate for reduced fractions whose
    denominator product exceeds `2^53`;
  - a dedicated slow-path table where the raw addition numerator exceeds the
    safe range but the final canonical result still fits, exercising the limb
    fallback rather than the cross-gcd fast path;
  - multiplication and division tables that force cross-reduction to cancel
    large factors before any intermediate product can overflow;
  - malformed `gcd`/`lcm` argument matrices covering `nothing`, booleans, text,
    decimals, out-of-range values, lists, records, and rational records;
  - two-argument `rational_reduce` denominator validation for zero,
    fractional, unsafe, text, boolean, list, and record inputs;
  - unsafe-result matrices proving `mul`, `add`, `sub`, `div`, and `pow` raise
    instead of returning corrupted values, plus safe cancellation cases;
  - an antisymmetric comparison grid checked against equality; and
  - canonical zero treatment across every accessor, predicate, and unary
    operation.
- `tests/math_rational_stress_test.rbl` — 8 deterministic tests:
  - a 100-iteration Park–Miller LCG sweep over mixed-sign fractions checking
    canonical denominators, reduced gcds, sum/difference/product identities,
    division inverses, comparison antisymmetry, and equality agreement;
  - a 150-iteration safe-boundary sweep with large numerators and small
    denominators checking additive inverses, subtraction of self, abs
    non-negativity, and division reconstruction;
  - an exhaustive `-25..25` comparison grid checked against exact integer
    cross multiplication;
  - a dense gcd/lcm sweep from 1 through 250 checking divisor properties,
    symmetry, sign invariance, zero behavior, and the `lcm = a*b/gcd` relation;
  - floor/ceil/truncate bound checks across negative, zero, positive, exact,
    and non-exact fractions;
  - power-identity sweeps covering `a^m * a^n = a^(m+n)`,
    `(a^m)^n = a^(m*n)`, and `a^n * a^-n = 1` for positive, zero, and negative
    exponents;
  - a 150-iteration near-boundary cancellation sweep;
  - a 250-iteration mixed-representation sweep proving record, short-record,
    and list inputs reduce to the same canonical value, text spelling, and
    integer/zero predicates.
- `tests/math_rational_slice3_hardening_test.rbl` — 9 cross-reduction, gcd/lcm,
  rounding, power, malformed-shape, min/max tie, overflow, and internal-helper
  regression tests.
- `tests/math_rational_slice3_extra_hardening_test.rbl` — 9 malformed-input,
  zero-division, safe-boundary, power, predicate, and canonical-spelling tests.
- `tests/math_rational_slice3_boundary_regression_test.rbl` — 6 tests pinning
  exact cancellation and reduction at the safe ceiling, overflow rejection,
  gcd/lcm boundary values, power units, and boundary rounding/conversion.
- `tests/math_rational_slice3_differential_test.rbl` — 26 deterministic
  batches replaying add, subtract, multiply, divide, compare, equality,
  min/max, floor, ceil, truncate, gcd, lcm, and power vectors cross-checked
  against Python's `fractions`, `math.gcd`, and `math.lcm`.
- `tests/math_rational_slice3_robustness_test.rbl` — 10 tests covering direct
  helper validation of `_mr_is_finite`, `_mr_safe_mul`, `_mr_mul_fits`, and
  `_mr_add_fits`, fit-probe sign/ceiling combinations, negative safe powers of
  `-1`, min/max ties, canonical field precedence, explicit-`nothing` reduce
  calls, exact-multiple rounding, large shared-denominator cancellation, and
  all zero representations.
- `tests/math_rational_slice3_fuzz_regression_test.rbl` — 3 deterministic
  batches of frozen vectors generated offline with Python's `fractions`,
  covering 90 mixed-scale arithmetic/comparison tuples, 80 rounding/accessor/
  predicate/text tuples, and 60 gcd/lcm plus 70 integer-power tuples. The
  suite is seeded and literal-only, so it is reproducible without runtime
  randomness.
- `tests/math_rational_slice3_helper_guard_test.rbl` — 4 tests pinning the new
  limb-helper guards: `_mr_udigits` rejects malformed values and keeps the
  canonical limb encoding for zero, negative, and multi-limb inputs;
  `_mr_udigits_trim` rejects non-list/empty vectors while trimming trailing
  zeros; `_mr_limbs_to_number` rejects malformed containers and converts
  multi-limb values; and public arithmetic stays exact beside those guards.

## Verification

- `bash ops-core/verify.sh math_rational target-repo` (run from the ops
  workspace root): exit 0,
  `[PASS] Package 'math_rational' passed delta verification (14 test file(s))`.
- Canonical `.rbl` suites: 108/108, 19/19, 15/15, 9/9, 9/9, 6/6, 26/26,
  10/10, 8/8, 8/8, 3/3, and 4/4 passing.
- Backward-compatible `.rb` suites: 108/108 and 19/19 passing.
- `rb lint` on the canonical source and all `.rbl` test suites: exit 0.
- `rb format --check` on the canonical source: exit 0. The large deterministic
  vector tables in several test suites are intentionally kept one-entry-per-line
  for reviewability, so the current formatter reports that it would collapse
  them; this is a layout preference, not a verification failure.
- No `[BLOCKED_BY_CORE]` condition was encountered.

## Attribution

The canonical-reduction, sign-normalisation, comparison, floor/ceil/truncate,
and power semantics follow the battle-proven `num-rational` crate
(MIT OR Apache-2.0), https://github.com/rust-num/num-rational, and Python's
standard-library `fractions` module (PSF-2.0). This package is an original pure
Redblue implementation with no copied upstream source, no C/Rust shims, and no
FFI.
