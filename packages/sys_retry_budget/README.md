# sys_retry_budget

Pure-Redblue Google SRE-style adaptive retry budget & token-based retry throttling.

## Features

- Dual-mode throttling:
  1. **Token-bucket retry throttle** (Google SRE Ch. 21: `tokens`, `max_tokens`, `threshold = max_tokens / 2`, `+1` on success, `-token_cost` on retry/failure)
  2. **Sliding-window retry ratio budget** (`ttl_ms`, `min_retries_per_sec`, `retry_percent` cap over recent request window)
- Per-route budgets and global fleet fallback budget
- Exponential backoff with deterministic jitter helper (`backoff_ms`)
- Health state classification (`healthy`, `degraded`, `shedding`) and telemetry report
