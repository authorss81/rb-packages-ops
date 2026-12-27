# math_special_functions — Implementation Ledger

Package: `packages/math_special_functions` (pkg-math-286)
Concept: `math_math_special_functions`

## Scope

Implemented the requested pure Redblue special functions: `gamma`,
`ln_gamma`, `beta`, `erf`, `erfc`, and `digamma`. The package is new, so there
was no existing source or test code to preserve. It uses canonical `.rbl`
source and test files with package-local and repository module links for
Redblue's resolver. No FFI, C/Rust shims, placeholders, or TODOs are present.

## Numerics

- `gamma` uses exact factorial evaluation for small positive integers,
  Lanczos log-Gamma evaluation for other positive reals, and the reflection
  formula for negative non-integers.
- `ln_gamma` returns `ln|Γ(x)|`, using logarithmic reflection for negative
  non-integers so that near-pole magnitudes remain representable.
- `beta` evaluates `exp(ln Γ(a) + ln Γ(b) - ln Γ(a + b))` for positive real
  arguments.
- `erf` uses a power series for `|x| < 2` and the continued fraction for the
  upper incomplete gamma function for `|x| >= 2`; `erfc` is derived from it.
- `digamma` uses recurrence to a stable asymptotic tail for positive inputs
  and reflection for negative non-integers.

## Domain and failure rules

- `gamma`, `ln_gamma`, and `digamma` reject `0` and all negative integers with
  catchable `math_special_functions: domain error:` failures.
- `beta` rejects non-positive real arguments.
- Non-numeric or non-finite inputs raise catchable domain errors.
- Results beyond the finite range raise catchable
  `math_special_functions: overflow:` errors.
- Underflowing magnitudes return `0` explicitly, including `gamma(-200.5)`
  and `erfc(30)`.
- Ordinary finite arguments target about `1e-13` relative error; acceptance
  values are covered to better than `1e-12` relative error.

## Acceptance checks

- `gamma(5) = 24` exactly and within `1e-12` relative error.
- `gamma(0)`, `gamma(-1)`, and other non-positive integers raise domain errors.
- `beta(2, 3) = 1/12` within `1e-12` relative error.
- `ln_gamma` is finite for positive inputs including `0.001`, `1`, and `1000`.
- `erf(0) = 0`, `erfc(0) = 1`, and `erf(-x) = -erf(x)` across samples.
- Reflection and known-value checks cover half-integers, negative
  non-integers, `erfc` complements, and digamma recurrence.

## Verification

- `bash ops-core/verify.sh math_special_functions target-repo`: exit 0.
- `rb test tests/math_special_functions_test.rbl`: 13 total, 13 passed.
- `rb lint` on the source and test files: exit 0.
- No `[BLOCKED_BY_CORE]` condition was encountered.

## Attribution

Lanczos coefficients, continued-fraction formulation, and recurrence
conventions follow Boost.Math (BSL-1.0, https://www.boost.org), the
public-domain Cephes library by Stephen Moshier, and public-domain
Abramowitz & Stegun reference tables. Implementation is original pure Redblue
with no copied upstream source, no FFI, and no C/Rust shims.
