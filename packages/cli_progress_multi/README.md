# cli_progress_multi

Multi-task terminal progress manager written in pure Redblue.

## Features

- Concurrent task progress bars with customizable bar width and themes (`unicode`, `ascii`, `blocks`)
- Spinner state management (`dots`, `line`, `arc`, `bounce`) for indeterminate tasks
- Exponential Moving Average (EMA) throughput calculation and smoothed ETA estimation
- Human-readable duration (`1h 02m 05s`), rate (`1.25 MB/s`), and byte/count formatting
- Full task lifecycle: `add_task`, `update_task`, `tick_task`, `complete_task`, `fail_task`, `pause_task`, `resume_task`, `remove_task`
- ANSI frame buffer rendering with cursor-up/clear-line control, diffing, and `NO_COLOR` fallback
- Aggregate summary statistics across all active, completed, and failed tasks
