# data_lru_cache — pkg-fix-500 Review Hardening Ledger

Package: `packages/data_lru_cache` (pkg-fix-500)

Scope: resolve review findings while preserving existing public API and tests.

## Changes

- Record-key enumeration honesty: updated `src/data_lru_cache.rbl`,
  `src/data_lru_cache_records.rbl`, mirrored `modules/` copies, README, and
  tests to state the actual contract. Native `keys(record)` still materializes
  all top-level field names; the package enforces field-count, per-name and
  cumulative UTF-8 byte caps, and uniqueness immediately after that single call
  and before any field-value traversal. The missing lazy/bounded core primitive
  is recorded as OOS-006 (`[BLOCKED_BY_CORE]`) in
  `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md`; the misleading test claim that the
  bridge “stops collecting keys once max_fields is reached” was removed.
- Handle revocation semantics settled and documented: `get` advances only
  observation revision in the same mutation epoch, so a same-epoch handle
  predating `get` is documented and explicitly tested as valid for every
  mutator (`put`, `evict`, `clear`, `delete_cache`). `put`/`evict`/`clear`
  epoch bumps and `delete_cache` registry removal invalidate stale handles for
  every read and mutator, with expanded mutator-rejection coverage.
- Removed the dead, drift-prone `_lru_key_schema_ok` helper; live key
  normalization/validation remains centralized through `_lru_normalize_key`
  and `_lru_key_token`, with added public-API tests for exact UTF-8 byte caps
  (including multibyte text), safe-number bounds, and non-scalar key rejection.
- Made lazy bootstrap real: the runtime starts unbuilt and is materialized on
  the first API call only after ambient builtin attestation, failing closed
  with a package-prefixed error if a builtin was shadowed before first call.
  The built closure table is retained in a module-load fiber cell so its
  mutable registry state survives across exported calls (Redblue module-local
  assignment inside functions does not), then reused on subsequent calls.
  Added `tests/data_lru_cache_bootstrap_attestation_test.rbl` for the
  fresh-process pre-call shadow failure path and updated the existing
  bootstrap tests/comments.
- Replaced wall-clock assertions in retained-eviction and cyclic-value tests
  with deterministic state/counter/atomicity invariants.

## Verification

- `rb test` on the updated and new data_lru_cache test files.
- `bash ops-core/verify.sh data_lru_cache target-repo`: exit 0.
