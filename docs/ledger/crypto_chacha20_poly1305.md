# crypto_chacha20_poly1305 — Delivery Ledger

Package: `packages/crypto_chacha20_poly1305` (pkg-crypto-131)
Concept: `crypto_crypto_chacha20_poly1305`
Scope: RFC 8439 ChaCha20-Poly1305 AEAD in pure Redblue, including detached and
combined seal/open APIs, typed result companions, typed length/counter errors,
and constant-time tag comparison.

## Implementation

`src/crypto_chacha20_poly1305.rbl` is the canonical implementation and
`modules/crypto_chacha20_poly1305.rbl` is a symlink to it. The existing ChaCha20
block, stream cipher, Poly1305, tag composition, and RFC 8439 vectors were
preserved. Remediation changes are backwards compatible:

- `_cp_fail` records the typed error code and detail before raising so the
  non-throwing `*_result` companions return the actual failure kind instead of a
  generic `invalid_input`. This is required because Redblue's caught runtime
  error value does not expose the original assertion text.
- `_cp_counter` now distinguishes a negative counter (`invalid_counter`) from a
  value above `4294967295` (`counter_overflow`) and still rejects fractional or
  non-numeric counters.
- `chacha20_poly1305_check_length` now returns its documented typed
  success/`length_limit` record instead of raising, so callers can validate the
  AEAD limit without allocating the message.
- Combined and detached APIs remain aliases of the same verified AEAD path.
- `_cp_is_byte`/`_cp_to_bytes`, counters, limb values, and length records
  normalize `-0` to `+0`, and `_cp_is_error` only treats records with `ok: no`
  or a non-empty `error_code` as errors.
- `_cp_fail` includes an assert-independent empty-list index fallback, and
  throwing wrappers return its failure directly instead of an empty success
  sentinel. Result companions map unexpected caught exceptions to
  `internal_error`.
- A bounded per-call Poly1305 work budget (256 padded data blocks / 4096 bytes)
  rejects over-budget inputs with `work_limit` before stream or MAC work.
  `chacha20_xor`/`chacha20_xor_result` expose the counter-based stream path,
  exercising the previously unreachable counter-space overflow branch, and
  `chacha20_poly1305_seal_result`/`_open_result` expose combined result
  companions with distinct framing and MAC error codes.
- Text inputs now pass through exact native-regex UTF-8 byte accounting
  (`_cp_utf8_byte_length`, invoked by `_cp_check_text_bytes`,
  `_cp_safe_from_text`, and `_cp_convert_measured`) before full byte-list
  conversion. This stops multibyte DoS expansion early with `length_limit`,
  preserves `length_limit` before `work_limit`, and surfaces conversion
  failures as typed errors via `_cp_safe_from_text` rather than raw exceptions.
- AEAD encrypt/decrypt/open measure AAD, plaintext, ciphertext, and sealed text
  inputs without full conversion, then enforce the individual and combined
  padded Poly1305 block budget with `work_limit` before constructing full-size
  byte lists (`_cp_measure_input`, `_cp_measure_aad`, `_cp_convert_measured`).
  This closes the >4096-but-<=64KiB text conversion gap for all AEAD fields and
  combined text pairs.
- `_cp_tag` validates MAC input types, framing lengths, and work budget before
  deriving the one-time Poly1305 key (defense in depth / fail-fast ordering).
- The non-production security boundary is explicitly documented in source,
  README, and `rb.toml`: pure interpreted Redblue cannot guarantee formal
  constant-time execution or memory zeroization, so the package MUST NOT be
  used with production secret keys; production secret use requires a hardened
  constant-time backend/binding with documented wiping.
- Latent convenience conversion helpers `_cp_aad`, `_cp_plaintext`, and
  `_cp_ciphertext` now fail closed with `work_limit` when measurement reports
  `over_work` or a byte count above the 4096-byte operational budget, BEFORE any
  UTF-8 text conversion occurs. They are exported for direct unit coverage so
  the bounded-conversion invariant cannot regress through dead code.
- Raw cryptographic APIs fail closed unless the exact
  `chacha20_poly1305_non_production_acknowledgment()` token is supplied; result
  companions and tracked wrappers report
  `non_production_acknowledgment_required` with safe empty outputs. The
  exported secret/signing-oracle helpers (`_cp_runtime_secret_bytes`,
  `_cp_tracker_header_mac`, `_cp_tracker_header`, `_cp_nonce_provenance_mac`,
  `_cp_nonce_provenance_wrap`) were removed and generator-state MAC signing was
  inlined behind the process secret. `_cp_hex_equal_ct` now rejects malformed,
  non-canonical, and oversized equal-length inputs fail-closed without raw host
  errors; limb/rotate helpers validate caller operands; and tracker/generator
  authentication helpers validate canonical history, nonce identifiers, subkeys,
  and text conversions before use.

## Tests

`tests/crypto_chacha20_poly1305_test.rbl` covers the RFC 8439 sections 2.3.2,
2.5.2, and 2.8.2 vectors; empty plaintext with and without AAD; empty AAD;
multi-block AAD; tampered ciphertext, tag, AAD, key, and nonce; counter
overflow; the `2^38 - 64` AEAD limit; invalid keys, nonces, tags, counters, and
byte lists; block boundaries; determinism; and caller input preservation.

`tests/crypto_chacha20_poly1305_edge_test.rbl` adds an independent 256-byte
Python-`cryptography` cross-check vector, result-companion error codes, every
ciphertext/tag byte flip for a representative message, AAD spellings for empty
plaintext, the maximum 32-bit counter, and the length-limit boundary.

`tests/crypto_chacha20_poly1305_vectors_test.rbl` adds 16 fixed independent
vectors generated once with Python `cryptography` 46.0.5. The vector set spans
plaintext lengths 0, 1, 2, 15, 16, 17, 31, 32, 33, 63, 64, 65, 127, 128, 129,
and 200 bytes with AAD lengths from 0 to 100 bytes, exercising partial blocks,
exact block boundaries, multi-block messages, and multi-block AAD. Every vector
checks ciphertext, tag, and round-trip decryption.

`tests/crypto_chacha20_poly1305_utf8_adversarial_test.rbl` adds 4-byte astral
UTF-8 boundaries (16384/16385/16388/16389 emoji), 3-byte euro boundaries
(21845/21846 characters), Poly1305 fixed astral/all-0xff reduction vectors at
block and 4096-byte boundaries, combining/control/NUL/ZWJ text, opaque
malformed UTF-8 byte-list round-trips plus typed invalid-byte-value errors,
and regression coverage proving >4096-but-<=64KiB text inputs fail with
`work_limit` for plaintext, AAD, ciphertext, and sealed data, plus combined
AAD/plaintext, AAD/ciphertext, and AAD/sealed text block-budget boundaries
(4096/4112/65552 accepted work gate vs 4097/4113/65553 rejected).

`tests/crypto_chacha20_poly1305_conversion_gate_test.rbl` directly exercises
`_cp_aad`, `_cp_plaintext`, and `_cp_ciphertext` for the 4097-byte work-limit
boundary, the 65537-byte framing boundary, over-budget byte lists, malformed
types, and accepted boundary conversions.

`tests/crypto_chacha20_poly1305_review13_adversarial_boundary_test.rbl` adds
public-boundary tests for missing/wrong acknowledgment tokens, retired helper
seams and forging attempts, malformed provenance/generator state, malformed
arithmetic/limb/hex helper inputs, oversized equal-length hex, and tracker entry
MAC helper validation.

## Verification

- `rb test packages/crypto_chacha20_poly1305/tests/crypto_chacha20_poly1305_test.rbl`:
  11/11 passing.
- `rb test packages/crypto_chacha20_poly1305/tests/crypto_chacha20_poly1305_edge_test.rbl`:
  4/4 passing.
- `rb test packages/crypto_chacha20_poly1305/tests/crypto_chacha20_poly1305_vectors_test.rbl`:
  1/1 passing.
- `rb lint` on the canonical source and all three test files: exit 0.
- `ops-core/verify.sh crypto_chacha20_poly1305 target-repo`: exit 0, all package
  test files passed (including the review13 adversarial boundary suite).
- No `[BLOCKED_BY_CORE]` items: all required primitives are available in
  Redblue v0.16.1.

## Review slice 16 closure

- Verified in the runtime that Redblue exposes module functions through the
  imported namespace but module bindings/constants (including
  `_cp_runtime_secret_hex` and `_cp_runtime_secret_ok`) are not readable; added
  an explicit non-readability regression test and profile fields documenting the
  namespace boundary.
- Enforced the non-production acknowledgment on every raw crypto core seam.
- Hardened `_cp_xor8`, `_cp_xor32`, `_cp_le64`, `_cp_qr4`,
  `_cp_double_round`, `_cp_constant_equal`, and `_cp_decrypt_prepared` against
  malformed operands/tags fail-closed with typed errors, with adversarial tests.
- Added exact UTF-8 byte pre-measurement to `_cp_safe_from_text` and
  `_cp_convert_measured` before `bytes.from_text`, including max-length
  multibyte expansion tests.
- Retracted branch-free/constant-time claims in source comments, README,
  `rb.toml`, and the security profile because directly reachable validation
  branches operate on secret-derived limbs; fixed the review15 absorb test to
  assert the valid `[1,2,3]` input succeeds.

## Resumed closure (review slices 17-22)

- Fixed module-scope secret bootstrap: Redblue binds module functions only after
  executing module top-level statements, so calling module helpers from module
  top level fails at import with `Unknown function`. Replaced raw top-level host
  CSPRNG/hash/regex initialization with a fail-closed module state record that
  is bootstrapped lazily by the guarded UUID/digest helpers on first
  authenticated-state use; import performs no host crypto work and any host
  anomaly or malformed/duplicate/non-canonical sample leaves the secret
  unavailable. Added deterministic fault-injection tests around the shared
  bootstrap state transition.
- Bounded directly reachable `_cp_copy_list`, `_cp_slice`, and `_cp_wipe`
  helpers to 4112 entries with malformed/negative/non-whole/oversized
  rejection before copy loops.
- Added `chacha20_poly1305_trusted_store_contract()` and enforced tracked APIs
  (`chacha20_poly1305_enforced_tracked_seal/encrypt`) with a process-bound
  contract token plus bounded process-local rollback replay ledger, and added
  `chacha20_poly1305_hardened_backend_binding()` truthfully reporting the
  fail-closed non-production backend boundary.
- Retained the exported guarded bootstrap helpers and the review17-22 hardening
  fixes (canonical UUID/hex validation, non-byte helper rejection, tracker
  secondary-key limits, normalized `-0` tracker bytes, token-gated raw seams,
  and typed-error result companions), covered by the added resumed and review17
  through review23 test files.
- `ops-core/verify.sh crypto_chacha20_poly1305 target-repo` passes all package
  test files.
