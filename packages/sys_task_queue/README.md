# sys_task_queue

Pure-Redblue persistent-style work queue.

## Features

- Priority-ordered job scheduling (higher priority dequeued first, FIFO tie-breaker)
- Delayed visibility (`delay_ms`) and lease-based visibility timeouts (`lease_ms`)
- Explicit `ack`, `nack` with exponential backoff retry (`base_retry_ms * 2^attempt`), and `extend_lease`
- Automatic Dead-Letter Queue (DLQ) routing when `attempts >= max_attempts`, plus `requeue_dlq`
- Expired-lease visibility reclamation (`reclaim_expired`) and per-worker telemetry (`worker_stats`)
