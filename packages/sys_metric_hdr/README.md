# sys_metric_hdr

Pure-Redblue HDR-histogram-style latency recorder & Prometheus bucket exporter.

## Features

- Dynamic-range logarithmic-linear bucketed histogram (`lowest_value`, `highest_value`, `significant_digits` 1..3)
- Accurate quantile queries (`percentile`: p50, p90, p95, p99, p99.9)
- Exact `min`, `max`, `mean`, `stddev`, and `total_count` tracking
- Lossless `merge(h1, h2)` and JSON `snapshot` / `restore`
- Prometheus exposition format exporter (`export_prometheus`) with cumulative `le` buckets, `+Inf`, `_sum`, and `_count`
