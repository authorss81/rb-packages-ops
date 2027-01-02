# web_rate_sliding_log

Pure-Redblue rate limiter implementing both exact Sliding-Window Log and $O(1)$ Sliding-Window Counter algorithms:
- Exact per-timestamp sliding-window log with weighted cost, burst capacity, and exact `retry_after_ms`
- Hybrid sliding-window counter with previous-window overlap weighting
- Per-route quota router (exact path, prefix wildcard `/api/*`, method-scoped, default fallback)
- Standard `X-RateLimit-Limit`, `X-RateLimit-Remaining`, `X-RateLimit-Reset`, `Retry-After`, and IETF `RateLimit-*` header builders
