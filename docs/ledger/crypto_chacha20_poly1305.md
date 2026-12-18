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

## Verification

- `rb test packages/crypto_chacha20_poly1305/tests/crypto_chacha20_poly1305_test.rbl`:
  11/11 passing.
- `rb test packages/crypto_chacha20_poly1305/tests/crypto_chacha20_poly1305_edge_test.rbl`:
  4/4 passing.
- `rb test packages/crypto_chacha20_poly1305/tests/crypto_chacha20_poly1305_vectors_test.rbl`:
  1/1 passing.
- `rb lint` on the canonical source and all three test files: exit 0.
- `ops-core/verify.sh crypto_chacha20_poly1305 target-repo`: exit 0, 3 test
  files passed.
- No `[BLOCKED_BY_CORE]` items: all required primitives are available in
  Redblue v0.16.1.
