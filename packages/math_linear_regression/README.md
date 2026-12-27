# math_linear_regression

Pure Redblue ordinary least squares linear regression. The package fits a
straight line `y = slope * x + intercept`, predicts new values, reports the
coefficient of determination, and exposes the fitted slope and intercept. It
contains no FFI, C shim, or host dependency.

Concept id: `math_math_linear_regression`

## Install and import

The package exposes the module `math_linear_regression` from
`src/math_linear_regression.rbl` with importable copies under `modules/`. The
legacy `.rb` entry point remains present and byte-for-byte compatible.

```redblue
import math_linear_regression to L

set model to L.fit_linear([1, 2, 3], [2, 4, 6])
```

## Input forms

Every data-taking function accepts either of these forms:

- two lists of equal length, `xs` and `ys`;
- a list of points, where each point is `[x, y]` or `{x, y}`;
- a record `{xs: [...], ys: [...]}` or `{x: [...], y: [...]}`.

At least two points are required. Every coordinate and model coefficient must
be a finite Redblue number. When all x values are equal the line is not
identifiable, so fitting raises a runtime error instead of returning a
misleading slope. The record form additionally accepts `{points: [...]}`.

## Hardening

Fits use an origin shift and per-axis scaling before squaring, so large offsets
and unusually large magnitudes do not overflow the variance sums. `r_squared`
accumulates normalized residuals and deviations, making it scale invariant for
very large or very small values. Constant x, constant y, duplicate x values,
unsorted points, and two-point datasets are all handled explicitly. Malformed
lists, records, points, models, and prediction targets fail through the normal
`assert` / `try` / `catch` path. Slice 3 hardening adds permutation- and
affine-invariance stress sweeps, validates that fitted means and the
`r_squared` normalization scale stay finite, rejects a stray third argument
when predicting with a model, and rejects any argument beyond every public
function's documented arity while still accepting an explicit `nothing` in an
optional slot. The large axis spreads and the accumulated
variance/covariance terms are checked for finiteness before normalization, so
an unrepresentable spread fails immediately instead of propagating `NaN`.
The least-squares identities (zero residual sum and residuals orthogonal to
centered x) are asserted directly against the fitted model. Finite coordinate
differences that would overflow (for example opposite-extreme values such as
`1.7e308` and `-1.7e308`) are converted into structured runtime errors with
`try` / `catch` instead of leaking raw arithmetic failures. Record field
presence is checked in constant time with `collections.field`, avoiding
`keys(record)` materialization per point and per field. Cached scores validate
both `r_squared` and the `r2` alias while keeping `r_squared` as the score
precedence; a list-form model `[slope, intercept]` is explicitly rejected by
`r_squared` in every call shape so it is never mistaken for data. Scalar
prediction records may contain only `x` (extra metadata including `y` is
ignored), while list-form point records still require both numeric `x` and `y`.

## API

### `fit_linear(xs, ys)`

Fits the line by ordinary least squares and returns a model record. The model
contains the primary fields `slope` and `intercept`, the aliases `m` and `b`,
the sample count `n`, the means `mean_x` / `mean_y` (also `x_mean` / `y_mean`),
the fit quality `r_squared` / `r2`, and the original `xs`, `ys`, and
`predicted` values.

```redblue
set model to L.fit_linear([1, 2, 3], [2, 4, 6])
expect model.slope to be 2
expect model.intercept to be 0
expect model.r_squared to be 1
```

### `predict(model, x)`

Evaluates the fitted line at one x value and returns a number. When `x` is a
list, the result is a list of predictions; list entries may be numbers or point
records. A model may also be given as `{m, b}` or as `[slope, intercept]`.

```redblue
set model to L.fit_linear([0, 1, 2], [1, 3, 5])
expect L.predict(model, 3) to be 7
expect L.predict(model, [3, 4]) to be [7, 9]
```

The slope and intercept form is accepted too:

```redblue
expect L.predict(2, 1, 5) to be 11
```

### `r_squared(actual, predicted)`

Returns `1 - SS_res / SS_tot`, the coefficient of determination. A perfect fit
returns `1`. When all actual values are equal, the result is `1` for perfect
predictions and `0` otherwise.

```redblue
expect L.r_squared([2, 4, 6], [2, 4, 6]) to be 1
set score to L.r_squared([3, -0.5, 2, 7], [2.5, 0, 2, 8])
expect math.abs(score - 0.9486081370449679) < 0.000000001 to be yes
```

A fitted model can supply the values instead:

```redblue
set model to L.fit_linear([1, 2, 3, 4, 5], [2, 4, 5, 4, 5])
expect math.abs(L.r_squared(model) - 0.6) < 0.000000001 to be yes
expect math.abs(L.r_squared(model, [1, 2, 3, 4, 5], [2, 4, 5, 4, 5]) - 0.6) < 0.000000001 to be yes
```

### `slope_intercept(xs, ys)`

Returns the same fitted model record as `fit_linear`, which is convenient when
only the coefficients are needed. `slope(model)` and `intercept(model)` are
small helpers for reading those two fields.

```redblue
set coefficients to L.slope_intercept([1, 2, 3], [2, 4, 6])
expect coefficients.slope to be 2
expect coefficients.intercept to be 0
```

## Error behavior

Unmatched list lengths, fewer than two points, non-numeric or non-finite
coordinates, an empty or malformed point, a zero-variance x sequence, invalid
models, malformed three-argument `r_squared` calls, and any argument beyond a
function's documented arity raise a Redblue runtime error through `assert`.
`fit_linear` / `slope_intercept` reject a fourth argument, `predict` and
`r_squared` reject a fourth, and `slope` / `intercept` reject a third, while an
explicit `nothing` in an optional slot is still accepted. Tests exercise these
cases with `try` / `catch`.

## Attribution

The ordinary least squares formulas, model shape, and `rSquared(actual,
predicted)` semantics follow `simple-statistics` (ISC),
https://github.com/simple-statistics/simple-statistics, and the least-squares
semantics of `numpy.polyfit` (BSD-3-Clause),
https://github.com/numpy/numpy. This package is an original pure Redblue
implementation.

## Tests

Run the canonical suite from this directory:

```bash
rb test tests/math_linear_regression_test.rbl
```

The suite includes nominal, edge-case, malformed-input, specification, and
deterministic stress files. The Slice 3 additions are
`tests/math_linear_regression_slice3_hardening_test.rbl`,
`tests/math_linear_regression_slice3_extra_hardening_test.rbl`,
`tests/math_linear_regression_slice3_stress_test.rbl`,
`tests/math_linear_regression_slice3_final_hardening_test.rbl`,
`tests/math_linear_regression_slice3_overflow_affine_test.rbl`,
`tests/math_linear_regression_slice3_spec_edge_test.rbl`, and
`tests/math_linear_regression_slice3_prediction_consistency_test.rbl`. The
newest suites, `tests/math_linear_regression_slice3_robustness_test.rbl`,
`tests/math_linear_regression_slice3_stray_and_shape_test.rbl`, and
`tests/math_linear_regression_slice3_optional_and_shape_test.rbl`, cover
explicit spread guards, subnormal magnitudes, near-maximum constants, huge
representable offsets, mixed model-target combinations, rejection of arguments
beyond each public function's arity, explicit `nothing` trailing slots,
duplicate-x and constant-y datasets, and record-alias precedence. The
prediction-consistency suite locks the scalar-versus-list point-record contract
and drives the largest representable finite magnitudes through fitting,
prediction, and the coefficient of determination. The original `.rb` test file
is preserved and still passes alongside the `.rbl` files. The newest suite,
`tests/math_linear_regression_slice7_review_final_test.rbl`, covers
opposite-extreme subtraction overflow, explicit list-model rejection, cached
`r2` validation, metadata-heavy record field checks, and the documented
scalar/list point-record prediction shapes. The Slice 9 review-remediation suite,
`tests/math_linear_regression_slice9_review_remediation_test.rbl`, covers
underflow-safe finite slope recovery, near-score epsilon-snapping removal,
narrowed record-field error handling, and validation-message assertions for every
public function. Run every file from this directory with:

```bash
for f in tests/*.rbl tests/*.rb; do rb test "$f" || exit 1; done
```
