# authorss81/rb-packages-ops

Autonomous orchestrator for [`authorss81/rb-packages`](https://github.com/authorss81/rb-packages) (Redblue Consolidated Packages (<=12 Independent Worker Workflows, CAS Synced to rb-pkg)).

## Workflows
- `.github/workflows/worker.yml`: Up to 18 parallel OpenCode workers (2 reserved CI slots), executing `ops-core/dispatch.sh`.
- `.github/workflows/auditor.yml`: Automated domain gap auditor replenishing `phases.json`.
- `.github/workflows/nightly_sweep.yml`: Resumable 6-hour single-target delta sweep with cursor checkpointing.
- `.github/workflows/smoke_test.yml` & `smoke_parallel.yml`: Preflight validation for secrets, `phases.json`, and `rb` release tooling.
- `.github/workflows/triage_evaluator.yml`: Automated compiler regression vs. downstream obsolescence attribution.
