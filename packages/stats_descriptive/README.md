# stats_descriptive

Pure Redblue descriptive statistics. Every function accepts a flat list of
numbers, validates each member, and never mutates the caller's list. Invalid
inputs, empty samples where a value is required, and out-of-range probabilities
raise through Redblue's normal `try` / `catch` path.

## API

| Function | Result |
| --- | --- |
| `sum_values(values)` | Sum of the sample (`0` for an empty list). |
| `mean(values)` | Arithmetic mean. |
| `variance(values)` | Population variance (default). |
| `population_variance(values)` | Population variance, divided by `n`. |
| `sample_variance(values)` | Unbiased sample variance, divided by `n - 1`; needs at least two values. |
| `stddev(values)` | Population standard deviation (default). |
| `population_stddev(values)` | Population standard deviation. |
| `sample_stddev(values)` | Sample standard deviation. |
| `median(values)` | Middle value, or the mean of the two middle values for even-sized samples. |
| `min_max(values)` | Record `{min, max}`. |
| `minimum(values)` / `maximum(values)` | Smallest / largest value. |
| `value_range(values)` | `max - min`. |
| `quantile(values, p)` | Linearly interpolated quantile for `0 <= p <= 1`. |
| `percentile(values, p)` | Linearly interpolated percentile for `0 <= p <= 100`. |
| `quantiles(values, probabilities)` | List of quantiles for a list of probabilities. |
| `summary(values)` | Record with `count`, `sum`, `mean`, `variance`, `stddev`, `median`, `min`, `max`, and `range`. |

Sums use an exact expansion (Shewchuk partials, the algorithm behind Python's
`math.fsum`) with power-of-two scaling and magnitude partitioning, so thin
low-order terms survive cancellation next to huge operands in any order. The
mean divides that expanded sum by the count, scaling only when the raw sum would
overflow. Median and quantile interpolation use exact power-of-two scaling with
compensated two-product expansions for both weighted terms, then rescale once,
so asymmetric opposite-extreme values and subnormal samples round faithfully
without overflow or cancellation loss. Variance and standard deviation both
scale deviations before squaring or
rooting: standard deviation takes the square root before rescaling, so it stays
finite and subnormal-correct even when the variance itself would overflow or
underflow. A genuinely unrepresentable result still raises; for example
`variance([0, 3e154])` asks for a squared result larger than the finite number
range, while `stddev([0, 3e154])` remains representable. `value_range([-1e308,
1e308])` raises for the same reason, and a `summary` whose `sum` would be
unrepresentable raises as well. Because a summary is useful even when one
derived field cannot be represented, an unrepresentable `variance` or `range`
field is set to `nothing` while the other fields, including the directly
computed `stddev`, remain available. This mixed-shape contract is intentional:
`summary([0, 3e154]).variance` is `nothing` while its `stddev` is finite (and
similarly `summary([-1e308, 1e308]).range` is `nothing` while its `stddev` is
finite); only an unrepresentable `sum` raises. Zero results from `sum_values`
and `mean` are canonicalized to positive `0`, including for `[-0.0]` and
mixed-sign-zero cancellation.

## Example

```redblue
import stats_descriptive to S

set sample to [2, 4, 4, 4, 5, 5, 7, 9]
set stats to S.summary(sample)
say stats.mean          // 5
say stats.stddev        // 2
say S.median(sample)    // 4.5
say S.quantile(sample, 0.75) // 5.5
```

## Attribution

The two-pass variance formula and the `p*(n-1)` linear-interpolation quantile
definition follow the battle-proven semantics of NumPy statistics
(BSD-3-Clause) and Python's `statistics` module (PSF-2.0). The expansion sum
follows Shewchuk's algorithm as used by Python's `math.fsum`; the
power-of-two magnitude partitioning and the direct scaled standard deviation
are original additions. The implementation is original pure Redblue with no
C/Rust FFI, vendored source, or shims.

## Validation

Every sample member, probability, and percentile is checked with the same finiteness
rule used elsewhere in this repository: it must be a number, not NaN, and
`value - value` must be zero. The finiteness predicate is factored into explicit
flags so its NaN and infinity branches are directly covered, while every public
entry point also exercises host-boundary NaN and +/-Infinity construction
attempts. Malformed containers, foreign members, and out-of-range probabilities
fail through the package-prefixed `try` / `catch` path. `minimum`, `maximum`,
and `value_range` name themselves in their own error messages, and `quantiles`
sorts the sample once before evaluating all probabilities.

## Testing

The original `tests/stats_descriptive_test.rb` suite is preserved. Canonical
`.rbl` coverage adds `tests/stats_descriptive_test.rbl` (nominal contract),
`tests/stats_descriptive_hardening_test.rbl` (edge cases, malformed inputs,
alias agreement, non-mutation, extreme magnitudes),
`tests/stats_descriptive_stress_test.rbl` (large sequences, cancellation
chains, subnormal runs, reversal invariance, and batched quantiles), and
`tests/stats_descriptive_precision_test.rbl` (independent-oracle permutation
stability for lost low-order terms plus standard deviations whose variance
would overflow or underflow).
