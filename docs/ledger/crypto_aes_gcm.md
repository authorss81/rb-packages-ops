# crypto_aes_gcm — Slice 3 Hardening Ledger

Package: `packages/crypto_aes_gcm` (pkg-crypto-169)
Concept: `crypto_crypto_aes_gcm`
Scope: Slice 3 hardening (edge cases, malformed inputs, spec compliance, and
stress coverage). The existing public API, manifest, README contract, and all 50
original tests are preserved unchanged. Source changes are backwards compatible
and the new canonical/edge tests are additive.

## Changes

Source (`src/crypto_aes_gcm.rb`, mirrored byte-for-byte to the canonical
`src/crypto_aes_gcm.rbl` and `modules/crypto_aes_gcm.rb`):

- `aes_gcm_seal` now accepts an optional fifth `tag_length` argument (12–16).
  The default remains the full 16-byte tag, so every existing call is unchanged.
  An explicit length appends a matching truncated tag for legacy combined-output
  protocols.
- `aes_gcm_open` now accepts the same optional `tag_length` argument, splits the
  final `tag_length` bytes as the tag, and forwards that expected length to
  `aes_gcm_decrypt`. The default path still requires the full 16-byte tag, so a
  truncated combined payload cannot be opened accidentally without the opt-in.
  Short sealed values are rejected against the requested tag length.
- Ciphertext-record handling in `aes_gcm_decrypt` now distinguishes a real
  record tag from `{tag: nothing}`. A record whose `tag` field is a real tag is
  still rejected when a separate tag argument is also supplied (the ambiguous
  case), but a record with `{tag: nothing}` can be completed with an explicit
  tag. Missing tags still fail closed.
- No public function names, existing signatures, return shapes, valid-input
  behavior, key/nonce/AAD limits, or authentication semantics were changed.

Follow-up hardening pass:

- `_ag_expected_tag_length` is now evaluated at the very start of
  `aes_gcm_decrypt` and `aes_gcm_seal`. Malformed, fractional, out-of-range, or
  non-numeric `tag_length` values fail before record sniffing, key expansion,
  nonce conversion, or plaintext/ciphertext processing. The accepted range is
  unchanged (12–16, default 16).
- The source remains byte-for-byte mirrored across `src/crypto_aes_gcm.rbl`,
  `src/crypto_aes_gcm.rb`, and `modules/crypto_aes_gcm.rb`; `modules/*.rbl`
  continues to symlink the canonical source.

## Tests

Existing `tests/crypto_aes_gcm_test.rb` (50 tests) is untouched and still
passes, including the NIST SP 800-38D and McGrew-Viega vectors.

New canonical `tests/crypto_aes_gcm_test.rbl` (10 tests) gives the nominal NIST
surface plus compact assertions for:

- AES-128 block vector and non-96-bit nonce/AAD vector.
- Text and empty-payload seal/open round trips.
- Truncated seal/open tag lengths 12–16 and default-open rejection of truncated
  payloads.
- Explicit 16-byte tag length matching the default open path.
- `{tag: nothing}` records completed with an explicit tag.
- Invalid seal/open tag lengths (numeric, fractional, text, boolean).
- Truncated-tag tampering and silent-downgrade rejection.
- Malformed records and short sealed data.
- Omitted, `nothing`, empty-list, and empty-text AAD equivalence.

New `tests/crypto_aes_gcm_slice3_hardening_test.rbl` (11 tests) adds:

- Truncated combined-tag round trips across AES-128/192/256 and message lengths
  0, 1, 15, 16, 17, and 33.
- Non-96-bit nonce lengths 1, 8, 13, and 60 with truncated combined tags.
- AAD length boundaries 0, 1, 15, 16, 17, 31, 32, 33, 63, 64, and 65.
- Every tag byte tampered for tag lengths 12–16.
- Every ciphertext byte tampered under a 12-byte tag.
- Every AAD byte tampered under a 12-byte tag.
- `{tag: nothing}` records with explicit truncated tags 12–16.
- Truncated seals opened with mismatched longer tag lengths are rejected.
- Every sealed length shorter than the requested 12–16 byte tag is rejected.
- Malformed key, nonce, plaintext, AAD, sealed, and byte-list inputs raise
  catchable package-prefixed failures.
- Truncated seals are deterministic and do not mutate caller inputs.

New `tests/crypto_aes_gcm_slice3_vectors_test.rbl` (3 tests, 91 vectors) adds
independently generated known answers from a Python reference GCM built on the
`cryptography` package (Apache-2.0/BSD-3-Clause; test-time only, not a runtime
dependency). Coverage spans AES-128/192/256, 96-bit and non-96-bit nonces,
message lengths 0–129, and AAD lengths 0–33. Each vector checks both encryption
output and successful decryption.

New `tests/crypto_aes_gcm_slice3_edge_test.rbl` (6 tests) adds:

- Seal composition across AES-128/AES-256, 8- and 12-byte nonces, empty and
  non-block-aligned plaintexts, and every tag length 12–16. Each combined output
  is checked against `ciphertext || leading tag bytes` and reopened.
- Full-tag combined payloads rejected for every shorter explicit tag length, and
  a 15-byte combined payload accepted only with `tag_length = 15`.
- Record shapes: inline tag, missing tag with separate tag, `tag: nothing` with
  separate tag, extra fields, inline truncated tag, ambiguous inline-plus-
  separate tags, missing tags, and inline full tag with a truncated expectation.
- Malformed values at every public entry point (key, nonce, plaintext, AAD,
  ciphertext, tag, sealed data, and tag length), including booleans, records,
  fractional/negative/out-of-range numbers, empty lists, and multi-byte text.
- Non-96-bit nonce lengths 1, 8, 13, and 60 with 12- and 16-byte tags tampered at
  the first and last authenticated tag byte.
- Unicode text/list equivalence for keys, nonces, plaintexts, and AAD, plus
  encoded-byte cap checks for a 16-byte multibyte key, a 17-byte over-long key,
  a 4096-byte nonce, and 4098-byte over-limit nonce text.

New `tests/crypto_aes_gcm_slice3_stress_test.rbl` (4 tests) adds a compact
stress pass kept within the Redblue step budget:

- Block-boundary plaintext lengths (0 and 17) across AES-128 and AES-256 with
  combined tags at the 12- and 16-byte endpoints, each checked against the
  separated ciphertext/tag API and reopened.
- Block-aligned nonces of 16, 32, 48, and 64 bytes that exercise the
  GHASH-derived `J0` path, plus rejection when the final nonce byte is tampered.
- AAD-only messages (empty ciphertext) across all four AAD spellings and every
  truncated tag length 12–16, checking `seal == leading tag bytes`.
- Determinism of repeated encryption/sealing and no mutation of caller-supplied
  key, nonce, plaintext, or AAD lists.

New `tests/crypto_aes_gcm_slice3_hardening_extra_test.rbl` (7 tests) adds:

- Record shape rejection when `ciphertext` is absent or misspelled and when a
  conflicting explicit tag is supplied alongside an inline record tag.
- Wrong key, nonce, AAD, and tag-length fail-closed checks for truncated
  combined output.
- Empty nonce rejection and empty-plaintext support with a stable 16-byte tag.
- Non-byte list elements rejected for key, nonce, plaintext, AAD, tag, and
  sealed data.
- Byte-by-byte ciphertext tampering across AES-128/192/256.
- Non-96-bit nonce plus Unicode AAD seal/open round trip and tamper detection.

New `tests/crypto_aes_gcm_slice3_boundary_test.rbl` (5 tests) adds independent
limit coverage:

- Known answers for 128- and 129-byte nonces (GHASH-derived `J0`) across
  AES-128 and AES-256, including empty and non-block-aligned payloads.
- Empty-ciphertext authentication vectors across AES-128/192/256 with 12- and
  16-byte nonces.
- AES key-length acceptance at 16/24/32 bytes and rejection at every adjacent
  size (15, 17, 23, 25, 31, 33).
- A 16-byte AAD passed in the tag position fails closed for both inline-tag and
  `{tag: nothing}` records.
- `tag_length` validation ordering for `seal`, `open`, and `decrypt` across
  malformed numeric, fractional, text, boolean, record, and list values.

New `tests/crypto_aes_gcm_slice3_spec_test.rbl` (5 tests) pins the low-level
SP 800-38D block-format invariants that higher-level round trips can mask:

- The GCTR counter increments only its final 32-bit word, carries through
  0x000000ff, 0x0000ffff, and 0x7fffffff, and wraps 0xffffffff back to zero
  without touching the 96-bit prefix.
- The 64-bit length encoding is big-endian at 0, 1, 255, 256, 65536,
  0xffffffff, 0x100000000, and 0x100000001.
- Padding leaves empty and already-block-aligned input unchanged and pads one
  byte and 17-byte inputs with exactly the missing zeros.
- GHASH of empty and zero blocks is zero, GF(2^128) multiplication by zero is
  zero in either position, and XOR with the same value or zero behaves as an
  identity.
- Combined `seal`/`open` without an explicit tag length is byte-identical to
  the explicit 16-byte path across AES-128/192/256 and 8-, 12-, and 13-byte
  nonces, while 15- and 17-byte tags fail closed.

New `tests/crypto_aes_gcm_slice3_hardening_final_test.rbl` (4 tests) adds:

- A 1024-byte multi-block message under AES-192 with a 17-byte non-96-bit nonce,
  checked against reference-GCM prefix/suffix/tag bytes and decrypted, plus
  rejection when a middle ciphertext byte is changed and when the nonce list is
  one byte past the 4096-byte cap.
- A reference-GCM vector whose 12-byte tag is supplied as UTF-8 text (including
  NUL, control, and backslash bytes), accepted both as a separate tag and as an
  inline record tag, and rejected when tampered, extended, or supplied as
  multibyte text that encodes to 48 bytes.
- `aes_gcm_seal` equivalence between embedded-NUL text and encoded byte lists
  for plaintext and AAD at tag length 14, with reopen and AAD tamper failure,
  plus rejection of an out-of-range tag length.
- `aes_gcm_open` on a combined ciphertext-plus-tag payload supplied as UTF-8
  text, including rejection of the default 16-byte expectation, an appended
  byte, and a value shorter than the requested 12-byte tag.

## Verification

`rb test tests/crypto_aes_gcm_test.rb` → 50/50 passed.

`rb test tests/crypto_aes_gcm_test.rbl` → 10/10 passed.

`rb test tests/crypto_aes_gcm_slice3_hardening_test.rbl` → 11/11 passed.

`rb test tests/crypto_aes_gcm_slice3_vectors_test.rbl` → 3/3 passed (91 vectors).

`rb test tests/crypto_aes_gcm_slice3_edge_test.rbl` → 6/6 passed.

`rb test tests/crypto_aes_gcm_slice3_stress_test.rbl` → 4/4 passed.

`rb test tests/crypto_aes_gcm_slice3_hardening_extra_test.rbl` → 7/7 passed.

`rb test tests/crypto_aes_gcm_slice3_boundary_test.rbl` → 5/5 passed.

`rb test tests/crypto_aes_gcm_slice3_spec_test.rbl` → 5/5 passed.

`rb test tests/crypto_aes_gcm_slice3_hardening_final_test.rbl` → 4/4 passed.

`ops-core/verify.sh crypto_aes_gcm` exits 0.

No `[BLOCKED_BY_CORE]` items.
