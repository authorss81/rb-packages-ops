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
- Text inputs now pass through a chunked UTF-8 byte-accounting check
  (`_cp_check_text_bytes`, 4096-code-point chunks) before full byte-list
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

## Verification

- `rb test packages/crypto_chacha20_poly1305/tests/crypto_chacha20_poly1305_test.rbl`:
  11/11 passing.
- `rb test packages/crypto_chacha20_poly1305/tests/crypto_chacha20_poly1305_edge_test.rbl`:
  4/4 passing.
- `rb test packages/crypto_chacha20_poly1305/tests/crypto_chacha20_poly1305_vectors_test.rbl`:
  1/1 passing.
- `rb lint` on the canonical source and all three test files: exit 0.
- `ops-core/verify.sh crypto_chacha20_poly1305 target-repo`: exit 0, 7 test
  files passed (4/19/8/3/11/4/1 tests across the suite).
- No `[BLOCKED_BY_CORE]` items: all required primitives are available in
  Redblue v0.16.1.
