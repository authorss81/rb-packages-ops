# data_count_min_sketch

Count-Min Sketch, Conservative Update, and Heavy-Hitter top-k tracker in pure Redblue.

## Features

- **Dimensioning & Bounds**: `optimal_dimensions(epsilon, delta)` ($w = \lceil e/\varepsilon \rceil$, $d = \lceil \ln(1/\delta) \rceil$), `create_from_bounds`, and `error_bound`.
- **Point & Conservative Updates**: `add`, `add_batch` with optional `conservative_update` to tighten frequency estimates under skew.
- **Queries & Algebra**: `query` (min), `query_median`, `merge`, `inner_product`, `clear`, `fill_stats`.
- **Heavy-Hitter Top-K Tracker**: `create_heavy_hitters`, `hh_add`, `hh_add_batch`, `hh_top`, `hh_above_threshold`, `hh_query`.
