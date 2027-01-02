# data_csv_stats

RFC 4180 CSV parser and deep column profiler in pure Redblue.

## Features

- **RFC 4180 Parser**: `parse_csv` with custom `delimiter`, `quote`, `has_header`, `trim_cells`, escaped quotes `""`, and multiline quoted fields.
- **Numeric Statistics**: `min`, `max`, `sum`, `mean`, `variance`, `stddev` (sample & population), `median`, `q1`, `q3`, `iqr`, `p05`, `p95`, `p99`, `skewness`.
- **Cardinality & Nulls**: `null_count`, `null_rate`, `distinct_count`, `uniqueness_rate`, `top_values`.
- **Histograms**: `build_histogram(nums, bins)` with bin intervals, counts, and percentages.
- **Schema Inference**: `infer_type` detecting `integer`, `number`, `boolean`, `date_iso`, `email`, `text`, `empty` with confidence scores.
- **Outlier Detection**: `detect_outliers_iqr` and `detect_outliers_zscore`.
- **Report Formatting**: `profile_csv` and `format_profile_report`.
