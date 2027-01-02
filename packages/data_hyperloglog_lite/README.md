# data_hyperloglog_lite

HyperLogLog cardinality estimator in pure Redblue.

## Features

- **Precision & Registers**: `create_hll(precision, opts)` for $p \in [4, 14]$ ($m = 2^p$ registers) with exact $\alpha_m$ bias constants.
- **Estimation Regimes**: Harmonic mean raw estimate, **small-range Linear Counting** ($m \ln(m/V)$), and **large-range** 32-bit collision correction.
- **Set Algebra**: `merge`, `merge_many`, `union_cardinality`, `intersection_cardinality`, and `jaccard_similarity`.
- **Telemetry & Diagnostics**: `relative_error_stats` (standard error $1.04/\sqrt{m}$, 95% confidence interval, zero-register count, fill ratio, regime), `register_histogram`, `to_json`, and `from_json`.
