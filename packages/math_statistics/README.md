# math_statistics

Pure Redblue descriptive statistics for finite numeric samples.

## API

| Function | Result |
| --- | --- |
| `mean(values)` | Arithmetic mean. |
| `median(values)` | Middle value or midpoint of the two middle values; the input is not mutated. |
| `variance(values)` / `variance(values, sample)` | Population variance by default. A truthy `sample` flag switches to the unbiased `n - 1` denominator. |
| `population_variance(values)` | Population variance (`n` denominator). |
| `sample_variance(values)` | Unbiased sample variance (`n - 1` denominator); needs at least two values. |
| `standard_deviation(values)` / `standard_deviation(values, sample)` | Square root of the matching variance. |
| `population_standard_deviation(values)` / `population_stddev(values)` | Population standard deviation. |
| `sample_standard_deviation(values)` / `sample_stddev(values)` | Sample standard deviation. |
| `quantile(values, probability)` | Linear interpolation at `p * (n - 1)` (NumPy default / R type 7). |
| `quantiles(values, probabilities)` | Quantiles in the supplied probability order. |
| `percentile(values, percent)` | `quantile` with a percentage from 0 to 100. |
| `mode(values)` | Most frequent value; ties resolve to the smallest value. |
| `modes(values)` | All tied modes in ascending order. |
| `sum_values(values)` | Compensated sum; an empty list sums to zero. |
| `min_max(values)` / `minimum` / `maximum` / `value_range` | Bounds and range. |
| `summary(values)` | Record with count, sum, mean, variance, standard deviation, median, mode, min, max, and range. |

A truthy sample flag may be `yes`, `"true"`, `1`, or a `{sample: yes}` record.
`no`, `"false"`, `0`, and an omitted flag select population statistics.

## Invariants

- Samples must be non-empty lists of finite numbers. Empty samples, non-numeric
  members, NaN, and infinities raise a catchable `math_statistics:` error.
- Quantile probabilities must be finite and within `[0, 1]`; percentiles must
  be within `[0, 100]`.
- `median` and all quantile operations sort a defensive copy, so the caller's
  list is never reordered or modified.
- Variance uses a shifted/scaled two-pass deviation formula. Standard deviation
  roots the scaled ratio before rescaling, keeping huge or tiny samples finite.
- `variance([1, 2, 3], yes)` is `1`; `quantile([0, 10], 0.25)` is `2.5`.

## Attribution

Formulas and interpolation semantics follow Python `statistics` (PSF-2.0),
NumPy statistics (BSD-3-Clause), and simple-statistics (ISC). The implementation
is original pure Redblue with no FFI, native shim, or copied upstream source.
