# stats_descriptive — Slice 3 Hardening Ledger

Package: `packages/stats_descriptive` (pkg-pkg-139)
Concept: `math.statistics.descriptive`
Scope: Slice 3 hardening (edge cases, malformed inputs, spec compliance, and
stress coverage). The existing public API, manifests, README contract, and all
54 original tests in `tests/stats_descriptive_test.rb` are preserved unchanged.
New canonical files use the `.rbl` extension; the existing `.rb` source and test
remain supported and untouched.

## Changes

Source (`src/stats_descriptive.rb`, mirrored through the existing
`packages/stats_descriptive/modules/stats_descriptive.rb` and repository-root
`modules/stats_descriptive.rb` symlinks):

- Added the internal `_sd_is_finite` predicate (`is_number`, not NaN, and
  `value - value` is zero) and used it to validate every sample member,
  every probability, and every percentile. This keeps the package-prefixed `try` / `catch` error path
  authoritative for non-finite values instead of relying on later arithmetic.
  Error message text and all valid-input behavior are unchanged.
- Extracted `_sd_min_max_of(values, label)` so `min_max`, `minimum`, `maximum`,
  and `value_range` each report their own function name on malformed input.
  Previously the aliases emitted a `min_max` label. The returned record shape
  and results are unchanged; `summary` still uses the `min_max` label.
- Extracted `_sd_quantile_sorted(ordered, probability)` and reused it from both
  `quantile` and `quantiles`. `quantiles` now sorts the sample once and then
  validates each probability against the shared sorted list, instead of
  re-sorting for every probability. This preserves the `p * (n - 1)` linear
  interpolation (NumPy default / R type 7) and the original error labels while
  making large probability batches linear in the number of probabilities after
  one `O(n log n)` sort.
- No function names, signatures, record shapes, interpolation rules, or
  finite-input results were changed. All 54 original assertions still pass.

## Tests

Existing `tests/stats_descriptive_test.rb` (54 tests) is untouched and passes.

New canonical `tests/stats_descriptive_test.rbl` (8 tests):

- The classic eight-value summary and all population/sample aliases.
- Median, quantile, percentile, and multi-quantile interpolation.
- Min/max/range, single-value and constant samples, empty-sum behavior, and
  representative malformed-sample and out-of-range-probability failures.

New `tests/stats_descriptive_hardening_test.rbl` (20 tests):

- `_sd_is_finite` classification for ordinary, huge, subnormal, and foreign
  values.
- Every public measure rejects empty samples, malformed containers (string,
  number, `nothing`, record, boolean), and non-numeric / non-finite members.
- `quantile` and `percentile` reject negative, over-one, string, boolean,
  `nothing`, list, and record probabilities; `quantiles` rejects malformed
  probability containers and members, while empty probability lists still
  validate the sample.
- Probability boundaries `0` and `1`, near-boundary values, fractional
  percentages, and duplicate probability ordering.
- Alias agreement (`variance`/`population_variance`, `stddev`/`population_stddev`,
  sample standard deviation, min/max/range, summary fields).
- Non-mutation of both the sample and the probability list across every public
  function.
- Order invariance under two permutations for sum, mean, variance, sample
  variance, standard deviation, median, quantiles, bounds, range, and summary.
- All-zero, negative-constant, huge-constant, and subnormal samples, including
  `2^53` and `1e20` offsets with small representable spreads.
- Opposite extreme-value interpolation (`-1e308` to `1e308`) without overflow.
- Genuinely unrepresentable sums, ranges, summaries, and variances raise instead
  of returning infinity, while `mean` of huge constant values stays finite.
- Duplicate runs at exact interpolation indexes.

New `tests/stats_descriptive_stress_test.rbl` (6 tests):

- A 10000-value arithmetic sequence checked against closed-form sum, mean,
  population variance `(n^2 - 1) / 12`, sample variance, median, bounds,
  range, quantiles, and summary identities.
- A 5000-value sequence reversed end-to-end and compared measure by measure.
- 3000-element cancellation chains (`1e308`, `-1e308`, `1`) in two orders,
  preserving a unit total and `1 / 3` mean through compensated summation.
- 5000 copies of the smallest subnormal value (`2^-1074`) with exact mean,
  median, quantile, zero variance, and exact `tiny * 5000` sum.
- 4000 deterministic pseudo-random values, checked for summary consistency,
  `stddev^2 == variance`, the `n / (n - 1)` sample-variance relation,
  monotonic quantiles, and reversal invariance.
- 101 shared-path quantiles over 5000 values, compared against direct
  `quantile` calls, monotonicity, endpoint values, and duplicate probabilities.

## Slice 4 — Precision Hardening

- Replaced Neumaier compensation with a Shewchuk expansion (the algorithm
  behind Python `math.fsum`) plus power-of-two magnitude partitioning, so
  low-order terms survive huge cancellation in any input order and no
  intermediate addition overflows. `sum_values`, `mean`, and `summary.sum`
  share the same path.
- Split standard deviation from variance. `stddev`, `population_stddev`, and
  `sample_stddev` now root the scaled deviation ratio before rescaling, so they
  stay finite when the variance would overflow and keep the smallest subnormal
  instead of rounding to zero. `variance` still raises when its squared result
  is genuinely unrepresentable, and `summary` reports a finite `stddev` while
  setting an unrepresentable `variance` or `range` field to `nothing`.
- Added `tests/stats_descriptive_precision_test.rbl` with independent-oracle
  permutation checks for lost low-order terms and overflow/underflow standard
  deviation regressions.

## Verification

```sh
rb test packages/stats_descriptive/tests/stats_descriptive_test.rb
rb test packages/stats_descriptive/tests/stats_descriptive_test.rbl
rb test packages/stats_descriptive/tests/stats_descriptive_hardening_test.rbl
rb test packages/stats_descriptive/tests/stats_descriptive_stress_test.rbl
rb test packages/stats_descriptive/tests/stats_descriptive_precision_test.rbl
ops-core/verify.sh stats_descriptive "$PWD/target-repo"
```

Result: 97 tests total (54 existing `.rb` + 8 canonical `.rbl` + 20 hardening +
6 stress + 9 precision), all passing; delta verification exits 0. No
`[BLOCKED_BY_CORE]` items were encountered.

## Attribution

Formulas and interpolation semantics continue to follow NumPy statistics
(BSD-3-Clause) and Python `statistics` (PSF-2.0), as recorded in `rb.toml`.
The two-pass variance, the Shewchuk expansion sum used by Python `math.fsum`,
the power-of-two magnitude partitioning, and the direct scaled standard
deviation remain original pure Redblue additions. No FFI shims, vendored
source, or placeholders are present.
