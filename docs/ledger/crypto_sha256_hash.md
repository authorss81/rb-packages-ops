# crypto_sha256_hash — Slice 3 Review-Fix Ledger

Package: `packages/crypto_sha256_hash` (pkg-crypto-099)
Scope: Slice 3 review fixes. The existing public API, manifest, and all 26
original tests are preserved unchanged. Independent vectors, streaming checks,
malformed-tag coverage, state-invariant coverage, input-limit coverage,
packaging/API hardening, and the HMAC input-boundary correction were added.

## Changes

Source (`src/crypto_sha256_hash.rb`, mirrored through
`modules/crypto_sha256_hash.rb`):

- Added a documented maximum input size of 4096 bytes (`_csh_max_input`).
  `sha256_update` rejects oversized inputs before conversion when possible and
  enforces the limit on the cumulative message length after conversion. This
  keeps the pure interpreter path bounded well below the interpreter step
  budget and turns the previous CPU-DoS / step-budget failure into a clear
  package-prefixed error. `sha256_digest`, `sha256`, `sha256_bytes`, and
  `sha256_hex` inherit the guard through the update path.
- Corrected the HMAC message boundary. The 64-byte inner/outer pad states use a
  separate internal allowance (`_csh_max_hmac_input`, 4160 bytes) while the
  caller message remains capped at 4096 bytes, so messages of 4033 through 4096
  bytes are now accepted instead of raising or becoming `verify_hmac` false
  negatives.
- Prechecks HMAC keys and `constant_time_eq` inputs before list conversion, and
  caps both at 4096 bytes. Keys of 4096 bytes are accepted; keys or comparison
  inputs of 4097 bytes or more raise the package-prefixed size error.
- Replaced `export all` with an explicit export list containing only the
  documented public API. Internal `_csh_*` helpers are no longer exported.
- `_csh_state_ok()` requires the buffered byte count to be consistent with the
  total byte length (`length % 64 == length(buffer)`). Legitimate states
  produced by `sha256_init` / `sha256_update` already satisfy this invariant;
  forged records with a buffer that cannot follow from their declared length are
  rejected with a package-prefixed runtime error.
- No public signatures, return shapes, aliases, or existing behavior inside the
  valid-state and input-size limits were changed.

Packaging:

- Added `modules/crypto_sha256_hash.rb` as a symlink mirror of
  `packages/crypto_sha256_hash/src/crypto_sha256_hash.rb`, matching the other
  packages. Tests can now be run from the repository root with
  `rb test packages/crypto_sha256_hash/tests/<file>.rb`, as required by
  `AGENTS.md`, not only from the package directory.

Documentation:

- `README.md` now documents the 4096-byte input limit, the exact-limit test
  coverage, and the fact that `constant_time_eq` raises on malformed inputs
  (including `nothing`), unlike `verify_hmac`, which returns `no`.

## Tests

- `tests/crypto_sha256_hash_test.rb` — existing 26 tests (unchanged, passing).
- `tests/crypto_sha256_hash_hardening_test.rb` — existing 8 hardening tests
  with independent reference vectors generated with Python `hashlib` and `hmac`
  (used only to produce constants, not as a runtime dependency):
  - SHA-256 for deterministic binary messages of 20 lengths spanning 0, 1, 55,
    56, 57, 63, 64, 65, 119, 120, 127, 128, 129, 255, 256, 257, 511, 512, 513,
    and 1000 bytes; each is checked against both `sha256` and `sha256_hex`.
  - Incremental SHA-256 for sizes 55, 56, 63, 64, 65, 127, 128, and 129 across
    13 split points, including empty updates and both sides of every block
    boundary.
  - HMAC-SHA256 for 13 binary key/message pairs with key lengths 0, 1, 32, 63,
    64, 65, 127, 128, 129, 131, and 200 bytes and message lengths 0, 1, 55, 56,
    63, 64, and 65 bytes.
  - RFC 2104 long-key normalization: a 131-byte key produces the same tag as
    its 32-byte SHA-256 digest, while a 64-byte key does not.
  - Streaming HMAC across irregular chunk sizes (1, 2, 7, 31, 63, 64, 65, and
    128 bytes), including empty updates, with `hmac_final_hex` and raw
    `hmac_final` parity.
  - `verify_hmac` rejects empty, short, long, malformed, wrong-case, uppercase,
    byte-list, and invalid-byte tags without raising; correct hex, raw, and
    uppercase tags are accepted.
  - `constant_time_eq` checks every length from 0 through 129 plus a 1000-byte
    sequence, with differences at the first, middle, and last byte, unequal
    lengths in both directions, text/byte equivalence, and UTF-8 text.
  - Forged SHA-256 states with impossible buffered lengths are rejected by both
    `sha256_final` and `sha256_update`; a valid state with extra fields is still
    accepted.
- `tests/crypto_sha256_hash_limits_test.rb` — 10 tests:
  - A 4096-byte message hashes to an independent Python `hashlib` vector, while
    4097-byte inputs raise for `sha256`, `sha256_digest`, `sha256_update`
    (cumulative length), and `sha256_hmac`.
  - `constant_time_eq` raises for `nothing` in either position and for a record
    input.
  - A text HMAC key longer than the 64-byte block size is normalized exactly
    like the equivalent byte-list key.
  - A 64-character multibyte tag is rejected with `no` and no exception.
  - Oversized UTF-8 text is rejected by byte length (not character count).
  - `verify_hmac` returns `no` (no exception) when key/message exceed the input
    limit.
  - HMAC rejects oversized key material and oversized cumulative message
    updates.
  - HMAC messages of 4032, 4033, and 4096 bytes match independent Python `hmac`
    vectors; 4096 bytes also verifies successfully, and 4097 bytes raise.
  - HMAC keys of exactly 4096 bytes are accepted and match an independent
    Python `hmac` vector; 4097-byte keys raise and `verify_hmac` returns `no`.
  - `constant_time_eq` accepts 4096-byte inputs and raises for 4097-byte lists
    and for text whose UTF-8 encoding exceeds 4096 bytes.

## Verification

- `rb test tests/crypto_sha256_hash_hardening_test.rb`: 8/8 passing.
- `rb test tests/crypto_sha256_hash_limits_test.rb`: 10/10 passing.
- `rb test tests/crypto_sha256_hash_test.rb`: 26/26 passing.
- `bash ops-core/verify.sh crypto_sha256_hash ./target-repo` (run from the ops
  workspace root): exit 0, `[PASS] Package 'crypto_sha256_hash' passed delta
  verification (3 test file(s))`.
- `rb test packages/crypto_sha256_hash/tests/crypto_sha256_hash_test.rb` from
  the repository root: 26/26 passing (module mirror resolves).
- No `[BLOCKED_BY_CORE]` items.

## Attribution

SHA-256 continues to follow FIPS PUB 180-4 and RFC 6234; HMAC continues to
follow RFC 2104 and the RFC 4231 test vectors. API and state-layout inspiration
remains Go `crypto/sha256`, `crypto/hmac`, `crypto/subtle` (BSD-3-Clause) and
Python `hmac` (PSF-2.0), as recorded in `rb.toml`. This package is an original
pure Redblue implementation with no copied upstream source and no FFI shims.

# crypto_sha256_hash — Slice 2 Hardening Ledger (pkg-crypto-233)

Package: `packages/crypto_sha256_hash`
Scope: additive Slice 2 hardening only. All previous source files, manifests,
documentation, APIs, and 44 existing tests were preserved without deletion or
behavior change.

## Source and packaging

- Added canonical `src/crypto_sha256_hash.rbl` containing the identical hardened
  implementation already proven in `src/crypto_sha256_hash.rb`. The legacy
  `.rb` source remains in place for backward compatibility.
- Added `modules/crypto_sha256_hash.rbl` (package) and
  `modules/crypto_sha256_hash.rbl` (repository root) symlink mirrors. The
  `.rb` module mirrors are retained. Redblue prefers `.rbl` when both exist.
- Updated `package.json` `main` and `rb.toml` `entry` to point at the canonical
  `.rbl` source. The `concept_id` remains `crypto_crypto_sha256_hash`.
- No FFI, native shims, placeholders, TODOs, subprocesses, or external runtime
  dependencies were introduced.

## New hardening tests

`tests/crypto_sha256_hash_slice2_hardening_test.rbl` adds 12 independent tests
with loop-driven reference vectors and malformed-input matrices:

- SHA-256 reference vectors for lengths 0 through 128 (independent Python
  `hashlib` constants) sampled at 0, 1, 2, 3, 7, 31, 54, 55, 56, 57, 62, 63,
  64, 65, 66, 119, 120, 126, 127, and 128 bytes, checked through `sha256`,
  `sha256_hex`, and `sha256_bytes`/hex round-trip.
- Special-pattern vectors: 64 zero bytes, 64 `0xff` bytes, 4096 zero bytes,
  4096 `0xff` bytes, the two canonical quick-brown-fox sentences, and text/byte
  equivalence.
- UTF-8 byte-length boundaries for SHA-256: 2048 `é` (4096 bytes) and 1024
  emoji (4096 bytes) are accepted and match independent vectors; 2049 `é`
  (4098 bytes) and 1025 emoji (4100 bytes) raise the package-prefixed maximum
  size error.
- UTF-8 byte-length boundaries for HMAC and comparison: a 4096-byte text key
  and 4096-byte emoji message match an independent HMAC vector and verify;
  oversized text is rejected by `sha256_hmac`, `hmac_update`, and
  `constant_time_eq` with the package prefix.
- Incremental SHA-256 parity at every nearby split of sizes 0, 1, 55, 56, 63,
  64, 65, 127, 128, and 129 bytes, including empty updates and both sides of the
  55/56 and 64/65 boundaries.
- HMAC reference grid of 20 binary key/message pairs spanning key lengths 0, 1,
  31, 32, 55, 56, 63, 64, 65, 66, 127, 128, 129, 130, 131, and 255 bytes and
  message lengths 0, 32, 33, 55, 56, 63, 64, 65, 127, 128, 129, 130, 131, and
  257 bytes. Every case is also replayed through streaming `hmac_update` with
  irregular chunk sizes 1, 2, 3, 7, 16, 31, 32, 63, 64, and 65.
- A full 4096-byte HMAC message streamed through mixed chunk sizes 1, 2, 3, 7,
  17, 31, 63, 64, 65, 127, 128, and 255, checked against the one-shot tag and
  `verify_hmac`; a 4097-byte update is rejected.
- Malformed-input matrix: `nothing`, booleans, numbers, fractional numbers,
  negative bytes, out-of-range bytes, records, nested lists, and `nothing`
  inside byte lists across `sha256`, `sha256_digest`, `sha256_bytes`,
  `sha256_update`, HMAC key/message positions, and both `constant_time_eq`
  positions. Every error is a package-prefixed `Runtime` error.
- Forged-state matrix rechecks missing/invalid hash words, invalid buffer bytes,
  negative/fractional/overflow lengths, and buffers inconsistent with the
  declared length through `sha256_final`.
- `verify_hmac` hostile-input coverage: booleans, numbers, records, nested
  lists, invalid byte lists, wrong-length tags, appended/prepended bytes,
  non-hex text, and 4097-byte key/message/tag inputs all return `no` without
  raising; the valid tag still returns `yes`.
- Maximum-length finalization: a forged state at length 2305843009213693440
  (`2^61 - 512`, exactly representable and below the guard) hashes through the
  full 64-bit-length padding path and matches an independent reference vector.
  `2^61` and a length inconsistent with the buffered byte count are rejected.
- Full byte spectrum: the 256-value binary spectrum `0..255` and a 1024-byte
  repetition of that spectrum match independent SHA-256 and HMAC-SHA256
  vectors; the repeated pattern is also replayed through mixed-size incremental
  SHA-256 updates and verified as a hexadecimal HMAC tag.
- State immutability: `sha256_update`, `sha256_final`, `hmac_update`, and
  `hmac_final` leave caller states unchanged and can be finalized repeatedly.

The host step budget (32,000,000) is respected by splitting the largest UTF-8
boundary checks into separate tests; no package limit or public API changed.

## Verification

- `bash ops-core/verify.sh crypto_sha256_hash ./target-repo` (from the ops
  workspace root): exit 0, 4 test files, 56 tests passing
  (`12 + 8 + 10 + 26`).
- `rb test packages/crypto_sha256_hash/tests/crypto_sha256_hash_slice2_hardening_test.rbl`
  from the repository root: 12/12 passing.
- Existing tests remain green: original 26, hardening 8, limits 10.
- No `[BLOCKED_BY_CORE]` items.

## Attribution

The added tests use vectors generated with Python `hashlib` and `hmac` (PSF-2.0)
only as constants; no Python is invoked at runtime. SHA-256 continues to follow
FIPS PUB 180-4 and RFC 6234, and HMAC continues to follow RFC 2104 and RFC 4231,
as recorded in `rb.toml`.

# crypto_sha256_hash — Slice 3 Edge/Stress Ledger (pkg-crypto-272)

Package: `packages/crypto_sha256_hash`
Scope: additive hardening only. Every prior source file, manifest, document,
API, and test remains in place. No public behavior changed inside the existing
valid-input limits.

## Source hardening

- `_csh_data_ok()` now rejects byte lists longer than the documented 4096-byte
  input maximum before scanning their contents. The verify helpers use this
  predicate on untrusted keys, messages, and comparison operands, so an
  oversized attacker-supplied list returns `no` promptly instead of being
  walked element by element and then rejected by the hashing path.
- The `.rbl` canonical source and the legacy `.rb` source were updated
  identically; module mirrors continue to resolve to the same implementations.

## New tests

`tests/crypto_sha256_hash_slice3_edges_test.rbl` adds 8 tests:

- SHA-256 at exactly 4096 bytes assembled through mixed text/list updates,
  including empty appends and repeated finalization; one-byte overflow through
  both list and UTF-8 text updates raises a package-prefixed size error without
  mutating the caller state.
- HMAC-SHA256 with a 131-byte key and a 4096-byte message assembled through
  mixed updates, including empty appends; overflow raises atomically and the
  original state still finalizes to the independent reference tag.
- Verify helpers reject 8192-byte untrusted byte lists in key, message, data,
  digest, and tag positions without raising, while valid comparisons still
  return `yes`.
- Additional independent SHA-256 vectors for 130, 257, 512, 513, 1000, and 4096
  byte deterministic patterns plus 129 zero bytes and 129 `0xff` bytes.
- Independent HMAC-SHA256 vectors spanning key/message lengths around the
  55/56 and 63/64/65 padding boundaries and the 129-byte multi-block case,
  checked through one-shot, streaming, raw-byte, and verification paths.
- Maximum representable state length (`2^61 - 512`) finalizes through the
  64-bit length field; `2^61`, values above it, and buffers inconsistent with
  the declared length are rejected with package-prefixed errors.
- Extra fields remain ignored on SHA and HMAC states while booleans,
  fractional/extra hash words, invalid buffer bytes, non-list buffers, and
  non-numeric lengths are rejected by both `sha256_final` and `sha256_update`;
  malformed nested HMAC states are rejected by `hmac_update`.
- Empty-input alias parity across `sha256`/`sha256_hex`, `sha256_bytes`/
  `sha256_digest`, `sha256_hmac`/`sha256_hmac_hex`, `sha256_hmac_bytes`/
  `hmac_sha256`, streaming HMAC, verification aliases, and
  `constant_time_eq`.

## Verification

- `bash ops-core/verify.sh crypto_sha256_hash ./target-repo` (from the ops
  workspace root): exit 0, 7 test files, 81 tests passing.
- `rb test tests/crypto_sha256_hash_slice3_edges_test.rbl`: 8/8 passing.
- All prior test files remain green: 26 original, 8 hardening, 10 limits,
  12 slice2 hardening, 8 slice2 edge, 9 slice3 hardening.
- No `[BLOCKED_BY_CORE]` items.

## Attribution

The additional vectors were generated with Python `hashlib` and `hmac`
(PSF-2.0) as constants only; no Python runs at package runtime. SHA-256 still
follows FIPS PUB 180-4 and RFC 6234; HMAC still follows RFC 2104 and RFC 4231.

