# crypto_hkdf — Slice 3 Hardening Ledger (pkg-crypto-170)

Package: `packages/crypto_hkdf` (concept `crypto_crypto_hkdf`)

Scope: Slice 3 requeue hardening. All previous public APIs and test files remain
in place and passing; hardening only tightens malformed-input handling and
work/validation bounds inside the documented contracts.

## Source review and fixes

The existing `src/crypto_hkdf.rb` implementation was re-audited for the
Slice 3 failure classes: non-finite and fractional numbers, negative-zero
handling, UTF-8 scalar/byte limits and chunk-boundary preflight, malformed
streaming-state records, caller-input aliasing, HKDF work-budget accounting,
and RFC 5869 counter limits.

Review fixes applied:

- Streaming state records require `work` and verify it equals the number of
  full blocks implied by `length` and `buffer`; `work = 0` states must carry
  the SHA-256 IV hash. States with `work > 0` carry a per-state unkeyed,
  domain-separated SHA-256 checksum in the historical `auth` field over the
  full tuple. This is an integrity check, not authentication or a trust
  boundary: because the construction was unkeyed and its helpers were then
  reachable, callers could recompute it, and such states must never cross an
  untrusted trust boundary. (This was later superseded by keyed process-local
  capabilities and nested-closure helper isolation.) Naive edits and transplanted checksums still fail closed
  before untrusted input conversion.
- `sha256_update` rejects non-text/non-list data and oversized declared inputs
  before UTF-8 conversion or byte-list copying, enforces the 1,024-block
  budget on lower-bound lengths before conversion, and charges checksum
  verification/generation to that same budget.
- One-shot/streaming SHA-256 input bounds align with the reachable 1,024-block
  budget (`65,527` bytes), with exact-limit acceptance and over-limit
  rejection before hashing.
- `_sx_is_finite_number`, text-conversion helpers, and scalar-index probing
  catch host `Runtime failure`/`Runtime problem` errors and normalize them to
  package-prefixed `crypto_hkdf:` validation failures.
- Work-budget accounting is exact for SHA-256, HMAC key normalization, and
  multi-block HKDF expansion; zero-length expansion returns before HMAC work
  while preserving all validation.
- Internal compression helpers are ordered so `_sx_compress` and
  `_sx_compress_at` do not forward-reference `_sx_compress_at_core`.
- One-shot `sha256_digest`/`sha256_hex` and HKDF/HMAC message fast paths
  delegate hashing to the runtime `hash.sha256` primitive after validation
  and budget checks, with a one-time import cross-check against the local
  SHA-256 core. The local streaming SHA-256 core retains its behavior.
- Text preflight computes real UTF-8 byte bounds in bounded scalar chunks and
  probes offset>0 scalar slicing; malformed UTF-8 and byte-list items reject
  with field/index-specific messages. Negative-zero byte values and lengths
  normalize to positive zero.

## New tests

Existing suites from slices 2–12 remain untouched and passing, including
`tests/crypto_hkdf_slice6_edge_test.rbl`, `crypto_hkdf_slice7_review_hardening_test.rbl`,
`crypto_hkdf_slice8_review_hardening_test.rbl`, `crypto_hkdf_slice9_edge_coverage_test.rbl`,
`crypto_hkdf_slice10_review_hardening_test.rbl`, `crypto_hkdf_slice11_review_hardening_test.rbl`,
and `crypto_hkdf_slice12_review_hardening_test.rbl`.

`tests/crypto_hkdf_slice13_edge_test.rbl` adds 9 tests (one fresh edge/failure
test per exported function):

- `hkdf_extract`: 64-byte astral UTF-8 salt (16 scalars) matches an independent
  HMAC-SHA256 vector and explicit byte-list parity; a 16,384-character astral
  text encoding to 65,536 bytes is rejected by the 65,335-byte per-field cap.
- `hkdf_expand`: 32-byte astral UTF-8 PRK, variation-selector/astral info, and
  33-byte output match an independent reference and prefix property; oversized
  astral info is rejected on UTF-8 byte length.
- `hkdf_derive`: minimum one-byte output with absent salt matches an independent
  reference, whole-number float alias length parity, and oversized astral info
  rejection.
- `hkdf_sha256`: alias accepts whole-number float length and astral ikm matches
  derive; oversized astral ikm reports the byte cap.
- `sha256_init`: empty text/list updates keep the four-key no-auth state shape
  and empty digest; a forged work=0 IV is rejected while the fresh state works.
- `sha256_update`: split UTF-8 raw bytes `[240, 159]` + empty update + `[148, 145]`
  match the astral text digest; malformed trailing byte rejects and leaves the
  saved state usable.
- `sha256_final`: 55-byte padding boundary vector, repeat finalization without
  mutation, and out-of-range byte 256 in a 32-byte auth tag is rejected.
- `sha256_digest`: astral and variation-selector text match known vectors and
  byte lists; over-limit astral text and negative fractional bytes reject.
- `sha256_hex`: 55-zero-byte boundary vector is lowercase with no newline;
  negative fractional byte tail reports the byte index.

## Slice 17 review addition

Resumed work restored the committed hardened source and tests after an
interrupted replacement degraded state authentication and several suites. One
remaining edge defect was fixed: an empty `sha256_update(state, "")` or
`sha256_update(state, [])` on a genuine max-size state (`65,394` bytes,
`work = 1021`) was rejected because regenerating the identical auth tag would
exceed the 1,024-block budget. Empty updates now authenticate the state and
return a detached copy as a true no-op without re-charging tag or padding work.

`tests/crypto_hkdf_slice17_edge_test.rbl` adds 9 fresh cases (one per exported
function): record-field rejection and caller-byte detachment for
`hkdf_extract`; record PRK/info rejection at zero output for `hkdf_expand`;
deterministic first-invalid-field reporting for `hkdf_derive`; record ikm
rejection and absent-salt parity for `hkdf_sha256`; post-final reuse and hash
mutation isolation for `sha256_init`; the max-size empty-update boundary for
`sha256_update`; work-zero auth-field handling for `sha256_final`; and record
rejection plus empty-alias parity for `sha256_digest` and `sha256_hex`.

## Verification

- `rb test packages/crypto_hkdf/tests/crypto_hkdf_slice13_edge_test.rbl`:
  9/9 passing.
- `rb test packages/crypto_hkdf/tests/crypto_hkdf_slice17_edge_test.rbl`:
  9/9 passing.
- `rb test packages/crypto_hkdf/tests/crypto_hkdf_slice19_edge_test.rbl`:
  9/9 passing.
- All 47 test files under `packages/crypto_hkdf/tests/` pass via
  `ops-core/verify.sh crypto_hkdf target-repo` (exit 0).
- No `[BLOCKED_BY_CORE]` items.

## Slice 35 requeue hardening (pkg-crypto-170)

- Hardened `_sx_hash_words_guard` to return a normalized detached copy of the
  eight 32-bit chaining words instead of aliasing the caller-owned list, and
  to normalize negative-zero words to positive zero.
- Added `tests/crypto_hkdf_slice35_hardening_test.rbl` with one fresh
  edge/failure case per exported function: binary 64-byte zero-salt extract
  parity, one-byte all-zero-PRK expansion, independent empty-input derive
  reference, 65-byte zero-salt alias parity, malformed sibling isolation for
  fresh init states, negative-zero/fractional-index streaming updates,
  negative-zero work and forbidden auth on work-zero finalization,
  negative-zero digest bytes with nested-list rejection, and binary hex
  parity with record rejection.
- All existing test files remain intact and passing.

## Attribution

Reference constants were generated with Python `hashlib` and `hmac` (PSF-2.0)
and embedded as text only; no Python runs at package runtime. HKDF continues
to follow RFC 5869, SHA-256 follows FIPS PUB 180-4 / RFC 6234, and HMAC follows
RFC 2104 as recorded in `rb.toml`.


## Slice 18 review fixes

- Streaming-state documentation and comments now describe the `auth` field
  honestly as a recomputable unkeyed integrity checksum, not authentication
  or a capability; non-record errors describe the required record shape
  instead of claiming states must come from `sha256_init`/`sha256_update`.
- Whole-string text-preflight fallback helpers reject declared over-limit
  lengths before UTF-8 conversion, and direct field conversion helpers apply
  the same declared-length checks plus a post-conversion byte bound.
- The `sha256_digest` comment now matches the actual import-cross-checked host
  `hash.sha256` fast path.

## Slice 19 final review fixes

- Streaming states with `work > 0` now use opaque 32-byte random capability
  tokens (the historical `auth` field) backed by a process-local registry that
  stores and compares the full canonical state tuple: hash words, buffered
  bytes, total length, work counter, and private cumulative transition
  overhead. A caller cannot forge a nonzero-work state by recomputing an
  unkeyed checksum, and the `_sx_state_tag` / `_sx_state_tag_material` oracle
  helpers were removed. Work-zero states remain plain IV-pinned records.
- Every non-empty streaming transition charges one block of accountable
  overhead, persisted privately in the registry entry and included in update
  and final checks against the 1,024-block aggregate work budget. This keeps
  repeated tiny updates cumulative and bounded without exposing an extra public
  state field; empty updates remain true no-ops.
- `_sx_bytes_equal_ct` stays internal and is documented as a comparison for
  public fixed-length digest cross-checks, not secret or MAC verification.
- Slice 12/14/15 state-tag tests were aligned with the capability-token
  contract, and Slice 18 now pins removed-checksum-oracle rejection, token
  forgery/tampering/transplantation rejection, exact cumulative overhead
  boundaries, and a many-tiny-update regression that exhausts the aggregate
  work budget. README and `rb.toml` port notes document the final contract.

## Slice 19 resumed edge coverage

- Added `tests/crypto_hkdf_slice19_edge_test.rbl` with one fresh edge/failure
  case per exported function: boolean byte rejection and input immutability in
  `hkdf_extract`, zero-output boolean rejection in `hkdf_expand`, boolean salt
  rejection plus info detachment in `hkdf_derive`, record-field and max-length
  alias parity in `hkdf_sha256`, fresh `sha256_init` buffer independence,
  failed-update state reuse in `sha256_update`, malformed work-zero auth length
  rejection in `sha256_final`, boolean rejection and negative-zero parity in
  `sha256_digest`, and UTF-8/fractional-byte checks in `sha256_hex`.

## Slice 28 review hardening

- Removed importable dangerous internals (`_sx_process_secret`,
  `_sx_local_hmac_sha256_64`, `_sx_state_auth_tag_fast`,
  `_sx_state_auth_from_parts`, `_sx_state_mint_auth`,
  `_sx_capability_revocation_key`, `_sx_capability_revoked_count`,
  `_sx_revoke_capability`, and `_sx_host_raw_sha256`). Process-secret material
  is never returned by a helper and is cleared after the HMAC pads are cached;
  capability signing lives inline in `sha256_update` so no callable helper can
  sign an arbitrary tuple.
- Every capability HMAC block now routes through `_sx_host_sha256`, which runs
  the validated byte/work guards, lazy self-check, secret live probe, and
  periodic differential audit instead of calling the native primitive raw.
- The revocation ledger is a bounded 256-entry FIFO list; eviction ages out
  the oldest revoked key while recent replays remain refused, bounding memory
  under repeated finalization. Added a public regression test that churns past
  the cap and verifies both bounded eviction and recent-token revocation.
- Replaced private-helper tests in slice 24/25/26/27 with public-API coverage
  and added explicit negative tests for the removed dangerous helpers.
- Redblue still does not enforce `export` visibility for underscore helpers
  (see `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` OOS-003); this package therefore
  keeps internals secret-free and non-signing, and Slice 34 additionally
  isolates all helpers in nested closures behind the private `_sx_runtime`
  value so they are unreachable through the module handle.


## Slice 29 resumed hardening

- Kept the validated host-backed SHA-256 and HKDF HMAC paths on the live-probed
  host boundary with bounded periodic differential audits (`_sx_host_sha256`
  and `_sx_host_sha256_fast`) so 64 KiB-class boundary tests finish inside the
  interpreter step budget while capability HMAC blocks still route through the
  validated host boundary.
- Added `tests/crypto_hkdf_slice29_edge_test.rbl` with fresh edge/failure
  coverage for all nine exported functions: trailing malformed salt bytes,
  byte-based multibyte PRK floors, omitted-info normalization, negative-zero
  and fractional derive lengths, zero/maximum output handling in the alias,
  fresh-state independence, failed-update state reuse, forged state buffer and
  length rejection, empty/boolean digest parity, and trailing-NUL hex parity.
- `ops-core/verify.sh crypto_hkdf` passes all 48 test files.

## Slice 30 resumed hardening

- Preserved all existing source and the 47 passing test files.
- Added `tests/crypto_hkdf_slice30_edge_test.rbl` with fresh edge/failure
  coverage for every exported function: empty-salt normalization and record
  salt rejection in `hkdf_extract`; boolean info and string output-length
  rejection in `hkdf_expand`; negative-fractional length rejection plus
  prefix-stability in `hkdf_derive`; record ikm parity in `hkdf_sha256`;
  fresh empty-state field checks in `sha256_init`; empty list/text update
  no-ops in `sha256_update`; boolean/numeric state rejection in `sha256_final`;
  zero/float/record input rejection in `sha256_digest`; and full 0..255 byte
  coverage plus numeric-zero rejection in `sha256_hex`.
- No source changes were required; all prior behavior remains intact.

## Slice 31 review fixes (pkg-crypto-170)

- Removed all test-only fault-injection seams (`_sx_test_host_corrupt_over`,
  `_sx_test_host_clear_fault`, `_sx_test_process_generation_force`) and the
  reachable revocation mutator. Every host-reaching/helper path independently
  validates byte shape/domain, work budget, and host output shape; the lazy
  self-check, live probe, and periodic audit run through the guarded native
  entry, with a non-reentrant validated raw primitive behind explicit
  lifecycle flags.
- Replaced the saturating global Bloom revocation ledger with an exact,
  generation-scoped replay map keyed by the full 48-byte authenticated
  capability. Entries are inserted inline only after the prior capability was
  verified and superseded or consumed; no caller-reachable mutation helper
  exists, and replay queries are read-only. Replay refusal remains exact with
  no false positives. The intermediate Slice 32 384-entry capacity cap was
  removed by Slice 34 follow-up fixes: the map has no fixed global ceiling and
  never evicts entries, so exact revocations are retained without a churn
  exhaustion DoS.
- Bound state capabilities to an explicit OS CSPRNG byte primitive: strict
  canonical UUIDv4 samples from the runtime getrandom-backed `uuid.generate()`
  are decoded directly into raw bytes, checked for repeat/low-diversity output,
  retried boundedly, and fail closed. Secrets and nonces are raw CSPRNG bytes
  (no UUID text heuristics or nonce scrambling), and `auth` is now 48 bytes
  carrying the full 32-byte HMAC-SHA256 tag compared in full.
- Closed the host-integrity audit blind spot by adding deterministic pinned
  large-size boundary vectors (256, 1,024, 4,096, and 16,384 bytes) to the
  first-use self-check, and added periodic differential audits covering all
  accepted input sizes including multi-block and bulk inputs (empty inputs are
  audited on every tick).
- Added `tests/crypto_hkdf_slice31_review_fixes_test.rbl` covering removed
  seams/mutators, full-tag tampering at bytes 16–47, CSPRNG byte-input
  validation, read-only exact replay queries, and large-size host audit/helper
  validation. Updated slice 19/24/26/27 auth-length tests to the 48-byte
  contract.


## Slice 32 review round-2 fixes (pkg-crypto-170)

- Routed state-auth byte validation through the shared finite/byte guard with
  explicit negative-zero normalization and detachment, so malformed roles,
  booleans, fractions, out-of-range values, and hostile numerics produce
  prefixed errors.
- Hardened the constant-time comparator internals: finite, non-negative whole
  validation, 32-bit scalar bound, fixed 64-byte byte-list bound, byte-domain
  validation, negative-zero normalization, and prefixed malformed/oversized
  errors. Scalar equality now uses two 16-bit limbs whose squared differences
  sum to at most 8,589,672,450, below the 2^53 exact-integer range of
  IEEE-754 doubles.
- Pinned the OS CSPRNG host contract to Redblue v0.49.x's getrandom-backed
  `uuid.generate()` binding in source/docs/tests while retaining strict
  canonical UUIDv4, repeat, and low-diversity defense-in-depth checks with
  bounded retries and fail-closed behavior for unavailable/malformed hosts.
- Enforced internal ceilings on helper entry points including text preflight
  budget helpers, byte-list guards, field conversion helpers, and HMAC/HKDF
  work accounting helpers, and split eager `or` type/length guards into nested
  checks so malformed operands cannot leak unprefixed host errors.
- Added `tests/crypto_hkdf_slice32_review_round2_test.rbl` with coverage for
  auth guard malformed/negative-zero behavior, public SHA-256 boundary
  vectors, process-generation helper unreachability, CSPRNG uniqueness, hidden
  helper surfaces, fresh edge/failure cases for all nine exported functions,
  and uncapped replay churn with retained revocations.

## Slice 34 review follow-up fixes (pkg-crypto-170)

- Removed the replay map's fixed process-global capacity ceiling (formerly 384
  entries). Churn cannot exhaust a quota or block unrelated updates/finals,
  entries are never evicted, and exact revocations remain retained.
- Made process-generation isolation fail closed on non-procfs hosts: the
  source is read only from `/proc/self/stat` (first field); with no CSPRNG
  fallback, missing/unreadable/malformed procfs identity clears pads/replay
  state and raises prefixed `process generation source unavailable`.
- Extended periodic host-digest differential audits to every accepted input
  size, including multi-block and bulk inputs, with empty inputs always
  audited.
- Locked down all internal helpers (including `_sx_host_sha256_fast`,
  `_sx_host_digest_from_hex`, `_hk_equal_bytes_ct*`, and `_hk_equal_scalar_ct`)
  as nested closures stored in the module-private `_sx_runtime` value, exposed
  only through the nine public wrapper functions; underscore helpers are
  unreachable through the module handle.
- Replaced self-referential SHA-256 test assertions with fixed hashlib-pinned
  vectors for empty input, multibyte UTF-8 (`é🔑`), all 256 byte values, and
  padding/block boundaries.
- Added `tests/crypto_hkdf_slice34_review_followup_test.rbl` covering
  multi-block periodic audit ticks, hidden helper/module surface, uncapped
  replay churn with exact revocation retention and unrelated stream progress,
  procfs-bound capability uniqueness, and out-of-range auth boundary
  rejection.
- Verification: `bash ops-core/verify.sh crypto_hkdf target-repo` exits 0 with
  all test files passing; no `[BLOCKED_BY_CORE]` items.
