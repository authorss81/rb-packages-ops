# data_lru_k_cache

Scan-resistant LRU-K, 2Q, and ARC-lite cache in pure Redblue.

## Features

- **Policies**: `"lru_k"` (backward K-distance with configurable `k`), `"2q"` (probationary `T1` + protected `T2`), and `"arc_lite"` (adaptive `p_target` partitioning via `B1`/`B2` ghost lists).
- **Correlated Reference Period**: Prevents burst reads within `correlated_period` ticks from falsely promoting one-hit-wonder scan keys.
- **Ghost Lists**: Tracks recently evicted keys (`ghost_b1`, `ghost_b2`) to detect returning keys and adapt cache partitioning.
- **TTL Expiration**: Default and per-entry `ttl` with lazy expiration on `get`/`peek` and eager `cache_purge_expired`.
- **Telemetry**: `cache_stats` reports `hits`, `misses`, `hit_rate`, `evictions`, `expirations`, `ghost_hits`, `scan_rejections`, `t1_size`, `t2_size`, and `p_target`.
