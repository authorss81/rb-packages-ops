# sys_lease_table

Pure-Redblue distributed lease and lock table.

## Features

- Monotonic fencing tokens per resource to prevent split-brain stale writes
- Lease acquisition (`acquire`), re-entrant/idempotent owner check, and `verify_fencing`
- Heartbeat renewal (`renew`), explicit release (`release`), and safe owner transfer (`transfer`)
- TTL expiry sweep (`sweep_expired`) with eviction log and per-resource contention statistics
- Snapshot/export and human-readable lease table summary
