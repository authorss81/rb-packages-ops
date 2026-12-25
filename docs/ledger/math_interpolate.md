# math_interpolate — Implementation Ledger

Package: `packages/math_interpolate` (pkg-math-291)
Concept: `math_math_interpolate`

## Source

`src/math_interpolate.rbl` is the canonical pure Redblue implementation, with a
byte-for-byte `.rb` mirror for legacy tooling and importable symlinks under
`modules/`. There is no FFI, native shim, external process, placeholder, TODO,
or unfinished marker.

Implemented public functions:

- `linear_interpolate` — piecewise linear evaluation with first/last segment
  extrapolation;
- `polynomial_interpolate` — Newton-form polynomial from divided differences;
- `divided_differences` — Newton divided-difference coefficients;
- `barycentric_interpolate` — normalized barycentric polynomial evaluation;
- `cubic_spline` — natural cubic spline via a tridiagonal solve, with exact
  linear reduction for two knots;
- `evaluate` — dispatches on a model returned by any of the interpolation
  functions.

Every method accepts point lists, separate x/y lists, or x/y/points records;
scalar and list targets are supported, and exact knots are returned exactly.

## Validation

Finite samples, at least two points, and strictly increasing abscissae are
required. Duplicate abscissae, unsorted abscissae, insufficient data,
non-finite samples, malformed points/records, zero divisors or pivots, and
non-finite results raise catchable `math_interpolate:` errors. Validation runs
before arithmetic so the acceptance failures are explicit rather than generic.

## Tests

`tests/math_interpolate_test.rbl` contains 22 tests covering nominal values,
every input form, exact knots, vector targets, model reuse, extrapolation, and
the duplicate, unsorted, insufficient-data, non-finite, malformed, and
extra-argument failure paths.

`ops-core/verify.sh math_interpolate` exits 0 (22/22 tests passing).
