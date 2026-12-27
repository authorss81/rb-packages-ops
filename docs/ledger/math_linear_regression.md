# math_linear_regression — Slice 2 & Slice 3 Hardening Ledger

Package: `packages/math_linear_regression` (pkg-math-197)
Concept: `math_math_linear_regression`

Scope: Slice 3 hardening for edge cases, malformed inputs, specification
compliance, and deterministic stress testing. The Slice 2 API, canonical
`.rbl` source, mirrored `.rb` source, and every existing test are preserved.
All new files use the canonical `.rbl` extension. The package remains pure
Redblue with no C/Rust FFI, native shims, external processes, placeholders, or
unfinished markers.

## Source review and Slice 3 changes

`src/math_linear_regression.rbl` already carried the Slice 2 contract:
finiteness checks on coordinates and coefficients, origin-shifted and
component-scaled variance sums, scale-invariant `r_squared`, non-recursive
input unpacking, and catchable errors for malformed shapes, invalid models,
and degenerate x sequences. Slice 3 adds the following defensive changes in
both the canonical `.rbl` source and the mirrored `.rb` source:

- fitted `mean_x` and `mean_y` are validated as finite before the model is
  assembled, and `intercept` is derived from the validated `mean_y`;
- `r_squared` validates its normalization scale and normalized mean as finite
  before computing residual and total sums;
- the largest axis spreads and the accumulated variance/covariance terms are
  validated as finite before normalization, so unrepresentable spreads fail
  immediately instead of propagating `NaN` through the means;
- `predict` rejects a stray third argument when a model record or model list is
  supplied, instead of silently ignoring it;
- every public function now rejects an argument beyond its documented arity:
  `fit_linear` / `slope_intercept` reject a fourth argument, `predict` and
  `r_squared` reject a fourth, and `slope` / `intercept` reject a third; an
  explicitly passed `nothing` in an optional slot remains a valid call;
- scalar and list prediction share an `_lr_apply_x` coefficient evaluator, so
  both paths validate x and the computed value identically while list items
  still must be complete `[x, y]` or `{x, y}` points;
- the canonical `.rbl` source and the legacy `.rb` mirror are kept byte-for-byte
  identical, so either entry point exposes the same hardened behaviour.

The public API and all prior behaviour are unchanged except for the new
malformed-call rejection. All documented input forms remain supported:
separate `x`/`y` lists, a list of `[x, y]` or `{x, y}` points, `{xs, ys}`,
`{x, y}`, and `{points}` records.

## Tests

Existing suites (preserved unchanged, all passing):

- `tests/math_linear_regression_test.rb` — 40 tests.
- `tests/math_linear_regression_test.rbl` — 40 tests.
- `tests/math_linear_regression_api_contract_test.rbl` — 20 tests.
- `tests/math_linear_regression_edge_cases_test.rbl` — 19 tests.
- `tests/math_linear_regression_hardening_test.rbl` — 16 tests.
- `tests/math_linear_regression_more_hardening_test.rbl` — 27 tests.
- `tests/math_linear_regression_spec_compliance_test.rbl` — 7 tests.
- `tests/math_linear_regression_stress_test.rbl` — 5 tests.
- `tests/math_linear_regression_deep_edge_test.rbl` — 14 tests.
- `tests/math_linear_regression_slice2_hardening_test.rbl` — 31 tests.

New Slice 3 suites:

- `tests/math_linear_regression_slice3_additional_edge_test.rbl` — 12 tests:
  empty prediction lists, model predicted fallbacks, empty/singleton point
  containers, aliases, descending x, and stored-score recomputation.
- `tests/math_linear_regression_slice3_arg_contract_test.rbl` — 6 tests:
  stray-argument rejection, model plus point-list `r_squared`, malformed mixed
  targets, and stable valid-call behaviour.
- `tests/math_linear_regression_slice3_edge_hardening_test.rbl` — 15 tests:
  malformed record aliases, points fields, mixed point lists, model shapes,
  prediction arguments, and `r_squared` model payloads.
- `tests/math_linear_regression_slice3_extra_hardening_test.rbl` — 18 tests:
  malformed mixed numeric/point lists, point coordinate arity, empty point
  containers, bad triple arguments, mismatched direct `r_squared` lists,
  malformed models, noisy model consistency, and near-vertical datasets.
- `tests/math_linear_regression_slice3_final_hardening_test.rbl` — 8 tests:
  coefficient alias precedence, record alias precedence, recomputation from
  `m`/`b` models, large integer offsets, constant-x rejection families,
  uniform scalar/list prediction, and huge negative x offsets.
- `tests/math_linear_regression_slice3_hardening_test.rbl` — 30 tests:
  - flat lines over varied x, steep and shallow two-point lines, negative zero,
    and repeated coordinates;
  - record alias precedence, points-record metadata, x-only prediction records,
    mixed prediction lists, and reflected/offset `r_squared` invariance;
  - two-element `r_squared` edge cases, stored-score, predicted-value, and
    three-argument model branches;
  - mean metadata and intercept identity, zero residual sum, and residual
    orthogonality to centered x;
  - shift/scale transformations of slope, intercept, and `r_squared`;
  - malformed single lists, point coordinates, points records, primary alias
    records with fallbacks, stray prediction arguments, malformed x records,
    malformed point lists, stored models, model data branches, three-argument
    data, model helpers, and direct `r_squared` pairs.
- `tests/math_linear_regression_slice3_overflow_affine_test.rbl` — 9 tests:
  - non-representable x/y spreads and overflowing scalar, list, record, and
    triple predictions reject through the normal catch path;
  - `r_squared` rejects deviations and residuals that overflow;
  - arbitrary affine transforms of both actual and predicted lists preserve the
    score, and mean-only predictions score exactly zero;
  - y reflection/offset and x scaling transform coefficients predictably;
  - duplicated x pairs keep the supplied sample count, and prediction preserves
    order and affine steps for extreme x values.
- `tests/math_linear_regression_slice3_spec_edge_test.rbl` — 9 tests:
  - fitting separate lists, point lists, and points records leaves caller data
    unmutated;
  - a record model prefers `slope`/`intercept` over stale `m`/`b` aliases and
    ignores unrelated metadata;
  - a stored `r_squared` score is reused only for the identical y list and is
    recomputed for different data;
  - empty/singleton models and empty/singleton data pairs reject through
    `try`/`catch`, as do nested, string, nothing, and missing-field prediction
    targets;
  - two-point rising and falling lines stay exact.
- `tests/math_linear_regression_slice3_stress_test.rbl` — 6 tests:
  - a 10,000-point perfect line;
  - a 300-dataset LCG sweep with finite metadata, score range, length, and
    prediction/recompute agreement;
  - reverse and stride permutation invariance over 211 points;
  - `r_squared` stability across `1e-150` through `1e150` scales and a large
    offset with a representable unit;
  - 3,000 points in duplicate x groups;
  - a 100-dataset affine-transform sweep preserving coefficient relationships.
- `tests/math_linear_regression_slice3_prediction_consistency_test.rbl` — 15
  tests:
  - complete point records in prediction lists ignore stored y values and extra
    metadata while preserving order across mixed numeric, list, and record
    targets;
  - scalar x-only records stay accepted while list entries still require a
    complete point, including rejection of records missing y or carrying a
    non-numeric y coordinate;
  - numeric slope/intercept triples, `{m, b}` records, and `[slope, intercept]`
    lists predict complete point records identically;
  - empty and negative-zero prediction targets behave consistently for every
    model form;
  - the largest representable positive and negative finite magnitudes fit,
    predict, and score without leaving the finite range;
  - the finite helper accepts representable extremes, and two-point
    anti-correlated `r_squared` remains finite and exact at `1e308`.
- `tests/math_linear_regression_slice3_robustness_test.rbl` — 15 tests:
  - overflowing x and y spreads reject for separate lists, point lists, and
    points records, including a constant-y dataset whose x spread is not
    representable;
  - subnormal-scale and ultra-small normal datasets fit exact lines, while
    constant x at maximum, subnormal, and signed-zero magnitudes rejects;
  - huge x offsets with exact unit steps and huge y offsets with representable
    steps keep finite coefficients and accurate predictions;
  - maximum and minimum constant y values stay flat finite lines that predict
    the constant exactly;
  - huge and subnormal constant `r_squared` inputs stay in range, while
    residual overflow rejects through `try`/`catch`;
  - list and record models predict mixed complete point targets identically;
  - point records with maximum finite coordinates fit exactly;
  - symmetric `1e150` scales keep all metadata and predictions finite.
- `tests/math_linear_regression_slice3_stray_and_shape_test.rbl` — 9 tests:
  - `fit_linear` / `slope_intercept` reject a fourth argument, `predict` and
    `r_squared` reject a fourth, and `slope` / `intercept` reject a third;
  - explicitly passing `nothing` in an optional slot remains valid for fitting,
    prediction, and `r_squared`;
  - record fitting prefers `{xs, ys}` over `{x, y}` and `{points}`, prefers
    `{x, y}` lists over points, and falls back to points when the x/y aliases
    are not lists;
  - `r_squared` with a model and complete point records ignores a stale stored
    score and recomputes against the model coefficients.
- `tests/math_linear_regression_slice3_optional_and_shape_test.rbl` — 10 tests:
  - an explicit `nothing` in every optional trailing slot stays valid for
    fitting, prediction, `r_squared`, and the `slope` / `intercept` helpers;
  - empty prediction lists stay empty for record, list, and numeric model
    forms;
  - duplicate x groups, constant y, and descending negative coordinates fit
    exact lines while preserving caller order and sample counts;
  - constant actual values score `1` only for a perfect fit and `0` otherwise;
  - record models prefer `slope` / `intercept` over `m` / `b`, and all model
    forms agree on complete point-record predictions;
  - malformed point entries, mismatched record aliases, empty point containers,
    and undersized or mismatched `r_squared` pairs reject through `try`/`catch`.

## Verification

No `[BLOCKED_BY_CORE]` findings apply. From the ops workspace:

```bash
ops-core/verify.sh math_linear_regression target-repo
```

exits `0` after running all 23 `.rbl` and `.rb` test files (381 tests).
