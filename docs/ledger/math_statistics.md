# math_statistics — Implementation Ledger

Package: `packages/math_statistics` (pkg-math-284)
Concept: `math_math_statistics`

## Scope

Pure Redblue descriptive statistics with the required `mean`, `median`,
`variance`, `standard_deviation`, `quantile`, and `mode` entry points, plus
population/sample aliases, percentile helpers, bounds, and a summary record.

## Implementation

- Every public measure validates a defensive copy of the sample. Non-list
  containers, empty samples, non-numeric members, NaN, and infinities raise a
  catchable `math_statistics:` error instead of producing NaN or infinity.
- `variance` and `standard_deviation` default to population statistics. A truthy
  sample flag (`yes`, `"true"`, `1`, or `{sample: yes}`) selects the unbiased
  `n - 1` denominator; sample measures require at least two values.
- Variance uses a shifted/scaled two-pass deviation formula. Summation uses a
  Shewchuk expansion with power-of-two magnitude partitioning, and standard
  deviation roots the scaled ratio before rescaling so extreme finite samples
  stay in range.
- Quantiles sort a copy and interpolate at `p * (n - 1)` (NumPy default / R
  type 7). Probabilities outside `[0, 1]` and percentages outside `[0, 100]`
  are rejected. `quantile([0, 10], 0.25)` is exactly `2.5`.
- `mode` sorts a copy and returns the smallest value among tied modes; `modes`
  returns every tied mode in ascending order.
- No FFI, C shims, placeholders, TODOs, or external processes are used.

## Verification

- `rb test packages/math_statistics/tests/`
- `ops-core/verify.sh math_statistics`

Both commands pass with exit code 0.
