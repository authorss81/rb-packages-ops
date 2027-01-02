# sys_quota_tracker

Pure-Redblue multi-dimensional resource quota & billing tracker.

## Features

- Multi-tenant, multi-dimension resource limits (`soft_limit`, `hard_limit`, `unit_price`, `overage_price`)
- Two-phase quota reservations (`reserve`, `commit`, `rollback`) preventing concurrent over-allocation
- Direct usage recording (`consume`) with soft-limit warning alerts and hard-limit rejection
- Overage calculation, billing invoice breakdown, and per-tenant usage reports
- Period reset (`reset_usage`) while preserving configured limits and pricing tiers
