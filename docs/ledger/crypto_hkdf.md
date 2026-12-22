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
  the SHA-256 IV hash. States with `work > 0` carry a per-state keyed
  HMAC-SHA256 `auth` tag over the full tuple (domain-separated, stateless),
  so forged chaining words, buffers, lengths, or transplanted tags fail
  closed before untrusted input conversion.
- `sha256_update` rejects non-text/non-list data and oversized declared inputs
  before UTF-8 conversion or byte-list copying, enforces the 1,024-block
  budget on lower-bound lengths before conversion, and charges authentication
  tag verification/generation to that same budget.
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
  and budget checks, with a per-call independent pinned-digest revalidation
  and local-core cross-check. The local streaming SHA-256 core retains its
  behavior.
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

## Verification

- `rb test packages/crypto_hkdf/tests/crypto_hkdf_slice13_edge_test.rbl`:
  9/9 passing.
- All 31 test files under `packages/crypto_hkdf/tests/` pass individually with
  `rb test <file>` (exit 0).
- No `[BLOCKED_BY_CORE]` items.

## Attribution

Reference constants were generated with Python `hashlib` and `hmac` (PSF-2.0)
and embedded as text only; no Python runs at package runtime. HKDF continues
to follow RFC 5869, SHA-256 follows FIPS PUB 180-4 / RFC 6234, and HMAC follows
RFC 2104 as recorded in `rb.toml`.
