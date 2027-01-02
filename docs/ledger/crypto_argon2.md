# crypto_argon2 — Delivery / Blocker Ledger

Package: `packages/crypto_argon2` (pkg-fix-347)
Concept: `crypto_crypto_argon2`

## [BLOCKED_BY_CORE] Production hardened backend boundary

Status: **Open (`[BLOCKED_BY_CORE]`)** — production hashing/verification is
intentionally fail-closed and must not be represented as deployment-ready on
the shipped bridge.

The production facade (`src/crypto_argon2.rbl`) requires a non-shadowable
host-owned primitive chain before it will process credentials:

1. **Non-shadowable host-issued hardened-backend capability.** The current
   Redblue host exposes no unforgeable host-issued capability/handle. Redblue
   imports are shadowable/rebindable (tests already shadow
   `crypto_argon2_ffi_bridge` under `tests/modules/`), and Redblue records and
   strings are attacker-constructible. Therefore
   `hardened_backend_capability()` / `verify_hardened_backend_capability()`
   cannot form an in-process security boundary. The structured attestation and
   capability checks in `_a2_production_hardened_contract_met()` are a
   test-only validation-ordering seam, not a security boundary.
2. **Audited fd-anchored verified-inode library loader.** The host exposes only
   pathname-based `ffi.open` with no `openat`/verified-fd/`fstat`/`dlopen`
   handoff, so `fd_anchored_open()` / `loader_path_anchored()` cannot bind a
   validated inode to the loaded library and pathname opens are disabled.
3. **Raw byte-buffer secret transport primitive.** The host exposes no native
   raw-byte-buffer allocation/handoff primitive, so native secret buffers cannot
   be supplied without an audited host primitive.

Because these core primitives are absent, the deployable
`src/crypto_argon2_ffi_bridge.rbl` (and `modules/` symlink) reports `ok: no`
for hardened attestation/capabilities and aborts all native FFI entry points.
Consequently `argon2_production_hash(...)` and `argon2_production_verify(...)`
unconditionally reject with `crypto_argon2: non_production:` and
`argon2_facade_status().production_ready` is `no`.

Minimal reproduction (from `packages/crypto_argon2`):

```redblue
import crypto_argon2 to F
import crypto_argon2_production_bridge to P
// P.hardened_backend_capability().ok is no; loader_path_anchored() is no.
// F.argon2_facade_status().production_ready is no.
// F.argon2_production_hash(...) raises crypto_argon2: non_production: ...
```

No non-shadowable host primitive exists in Redblue v0.16.x for this boundary;
upstream core support is required before production activation can be claimed
or tested end-to-end. Test-support mocks in `tests/modules/` may emulate a
host-provided capability only to verify fail-closed validation ordering and are
**not** evidence of deployment readiness. The deployed bridge fail-closed path
is verified end-to-end by
`tests/crypto_argon2_pkg_fix_347_deployed_bridge_e2e_test.rbl` and
`tests/crypto_argon2_pkg_fix_347_host_ffi_integration_test.rbl`.

## Hardening applied in this slice

- Hard-bounded bridge orphan-report processing with
  `_a2_native_max_orphan_report_entries = 256`: entries beyond the ceiling are
  never walked; oversized reports fail closed after a bounded prefix is claimed
  and cleansed in bounded batches. Exact-decimal claimed-pointer dedup prevents
  aliased/tail pointers from double-cleanse/double-free.
- Enforced `_a2_production_hardened_contract_met()` inside every native-capable
  entry point (`_a2_native_open_backend`, `_a2_native_secret_alloc`,
  `_a2_native_hash_core`, `_a2_native_verify_impl`, `_a2_native_verify_core`),
  so direct calls to underscore internals cannot bypass the production gate.
- Bounded orphan-ledger recovery and zeroization on the throwing
  `bridge.secret_alloc()` path, alongside the ordinary allocator throw path.
- Added adversarial tests: direct underscore internal invocation, huge reports,
  claimed-pointer aliasing (including oversized tail reports), and
  throw-after-secret-allocation cleanup.
- Added explicit deployed-bridge end-to-end blocker/readiness tests and hard
  orphan-report ceiling tests.
- Recorded the missing non-shadowable host primitive in both this ledger and
  `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` (OOS-006).

## Existing working functionality preserved

- Pure-Redblue non-production test-vector Argon2d/Argon2i/Argon2id package
  (`tests/support/crypto_argon2_non_production.rbl`) remains intact and passing.
- Diagnostic native binding/status probes and all prior fail-closed hardening
  tests remain intact.
