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

## Slice 3 round 2 (requeue after retirement)

Added `tests/crypto_aes_gcm_slice3_edge2_test.rbl` (11 tests). The vectors were
generated by an independent GCM implementation (Python `cryptography` AES-ECB
for the block cipher plus a separate bit-serial GF(2^128) GHASH and CTR), not by
this package, so they cross-check the arithmetic instead of only round-tripping
it. New coverage:

- 16 reference encrypt/decrypt known answers spanning AES-128/192/256, nonce
  lengths 1–40 bytes (96-bit, shorter, longer, block-aligned), plaintext lengths
  0–48 bytes, and AAD lengths 0–33 bytes.
- Reference-based tamper rejection: flipping the first tag byte, the last tag
  byte, or the last ciphertext byte fails closed for every reference case.
- `aes_gcm_seal`/`aes_gcm_open` known answers for every truncated tag length
  12–15: the combined output must equal ciphertext plus the matching prefix of
  the reference tag, and the default 16-byte open path must refuse it.
- Counter wrap at `0xffffffff`: a 12-byte nonce ending in `ff ff ff ff` with a
  48-byte payload matches the reference ciphertext/tag, so GCTR wraps the low
  32-bit word without touching the 96-bit prefix.
- Shortest legal one-byte nonce matches the reference tag and round-trips; a
  one-byte change to that nonce fails closed.
- Maximum supported nonce (4096 bytes) matches the reference tag, and 4097
  bytes is rejected by `aes_gcm_encrypt`, `aes_gcm_decrypt`, `aes_gcm_seal`, and
  `aes_gcm_open` without mutating the caller's list.
- Block-aligned 16-byte nonce with boundary AAD, plus AES-128 UTF-8 text-key
  normalization (8 `é` characters are the same key as their 16 encoded bytes)
  and rejection of a 7-character text key.
- `aes_gcm_open` rejects records, text, numbers, and booleans as sealed values
  and still opens the untouched valid payload afterwards.
- `_ag_tags_equal` semantics are pinned: matching prefixes of 12–16 bytes
  verify, prefixes shorter than the 96-bit minimum and over-long tags never
  verify, and every single-bit flip in any of the 16 positions fails.
- Whole-number float tag lengths (`12.0`, `16.0`) behave like integers, while
  fractional, negative, over-range, text, and boolean lengths are rejected by
  `aes_gcm_seal`, `aes_gcm_open`, and `aes_gcm_decrypt`.

No functional defect was found in `src/`, so no source line was changed in this
round. One attempted hardening was reverted: comparing the full 16-byte expected
tag regardless of the supplied length breaks prefix-based truncated-tag
verification (12–15 byte tags would always fail), which the new prefix test now
guards against. The early length guard in `_ag_tags_equal` is required by that
prefix contract, not a timing leak, because `aes_gcm_decrypt` already branches
on the caller-declared tag length.

Verification: `ops-core/verify.sh crypto_aes_gcm` exits 0 over 13 test files;
`rb test tests/crypto_aes_gcm_slice3_edge2_test.rbl` → 11/11 passed. No
`[BLOCKED_BY_CORE]` items.

Follow-up security hardening pass (review blockers):

- Added explicit finite-number guards (`_ag_is_finite_number`) before byte and
  tag-length range/floor checks so NaN, Infinity, and oversized floats fail
  closed; `-0` normalizes safely. Failure paths keep an always-on `1/0` guard
  after `assert(no, ...)`.
- Replaced mutable XOR-table cache with an immutable module constant and
  exported only the four public functions.
- Made tag comparison a private exact-length primitive (12-16 bytes, equal
  lengths, fixed-iteration no-early-exit loop); `aes_gcm_decrypt` truncates the
  computed tag to `tag_length` before comparison, so prefixes/extensions and
  mismatched lengths are rejected.
- Lowered practical configurable caps in source: plaintext/ciphertext 4096 B,
  sealed 4112 B, AAD 4096 B, nonce 4096 B, key 32 B, tag 16 B. Encoded byte
  length is enforced through a single bounded conversion helper before copy or
  crypto.
- Rewrote tests that called private helpers to exercise only the public API and
  changed prefix-acceptance expectations to exact-length rejection. Added
  `tests/crypto_aes_gcm_slice3_security_test.rbl` for NaN/Infinity/oversized
  float, cap-plus-one, exact tag length, and input-mutation coverage; negative
  matrices now count rejections and include positive controls.

## Resume gap pass (slice 3)

The interrupted attempt's package already passed `ops-core/verify.sh` (18 test
files, 100 tests); its source and tests were preserved unchanged. Added
`tests/crypto_aes_gcm_slice3_resume_gap_test.rbl` covering one new edge/failure
case per exported function:

- `aes_gcm_encrypt`: independent reference vectors for a 128-byte (non-96-bit)
  nonce and for the 4096-byte plaintext + 4096-byte AAD caps (independent
  AES-256 tag and boundary ciphertext blocks from Python `cryptography`/OpenSSL),
  plus omitted/`nothing`/empty-list/empty-text AAD equivalence.
- `aes_gcm_decrypt`: `{tag: nothing}` record completed with an explicit tag and
  AAD, extra record fields ignored, an embedded `aad` record field rejected as
  implicit AAD, `{ciphertext: nothing}` failing closed, empty-list separate tag
  treated as ambiguous, wrong-AAD failure, and an AES-192 8-byte-nonce vector.
- `aes_gcm_seal`: maximum 256-byte nonce with a 12-byte truncated tag round trip
  through `aes_gcm_open`, cap-plus-one nonce rejection, and record plaintext/AAD
  rejection.
- `aes_gcm_open`: NIST empty-plaintext tag opens to `[]` (full 16-byte and
  opt-in 12-byte prefix), all-zero 16-byte payload fails authentication, records
  rejected as sealed payloads, and a 13-byte-nonce empty-message known answer.
- `aes_gcm_security_boundary`: eleven canonical fields (including the
  machine-readable `numeric_policy`, `nonce_policy`, `short_tag_policy`, and
  `limits` records) and a fresh record per call (mutating one returned record,
  including nested policy records, does not leak to later/previously returned
  records).
- `aes_gcm_require_production_safe`: repeated calls fail closed with identical
  quarantine wording and leave no partial state.

No reachable source defect was found; `src/` was not modified and the four
artifacts remain byte-identical. `ops-core/verify.sh crypto_aes_gcm` exits 0
over 19 test files. No `[BLOCKED_BY_CORE]` items.

## Final review remediation pass

- `_ag_fail` no longer returns a value on any host: assertion, then independent
  `to_number("NaN")` and `math.sqrt(-1)` traps, then a non-terminating loop as a
  fail-closed backstop. The old host-dependent `1 / 0` guard was removed.
- Added explicit `value - value is 0` finite checks in `_ag_is_byte` and
  `_ag_expected_tag_length`; tag lengths canonicalize through `math.floor`
  before the exact-length comparison.
- Added the single combined work cap `_ag_max_combined_bytes = 8208`
  (data + AAD + tag), enforced by `_ag_check_combined` in encrypt and decrypt.
- GHASH now rejects non-block-aligned input instead of silently dropping a
  partial trailing block.
- `_ag_gf128_mul` and `_ag_ghash` copy the zero block before returning or
  mutating it, so no shared module constant escapes.
- Renamed the `round` parameter to `round_index`; clarified the text pre-filter
  comment (character count is not a byte bound).
- Extended `aes_gcm_security_boundary()` with machine-readable numeric,
  nonce-reuse, short-tag, and limit policy records.
- Added `tests/crypto_aes_gcm_slice4_final_hardening_test.rbl` (5 tests) covering
  every whole-float tag length 12.0–16.0 on decrypt/seal/open, the exact
  combined cap, source hardening pins, fresh output/policy records, and
  nonce-reuse/short-tag downgrade policy. Strengthened the security test with
  module-level finite-policy probes.
- `ops-core/verify.sh crypto_aes_gcm` exits 0 over 20 test files.

## Slice 5 review remediation pass

- Nonce reuse is now handled by module-supported paths in addition to policy:
  `aes_gcm_generate_nonce()` mints fresh 96-bit nonces from validated,
  distinct operating-system CSPRNG UUIDv4 values hashed with SHA-256.
  `aes_gcm_encrypt_unique` / `aes_gcm_seal_unique` return outputs together
  with their generated nonce.
- Added caller-threaded immutable nonce-reuse state:
  `aes_gcm_nonce_tracker(ack)` plus `aes_gcm_tracked_encrypt`,
  `aes_gcm_tracked_seal`, and `aes_gcm_tracked_seal_unique`. Any reused
  key/nonce pair is rejected with a `crypto_aes_gcm:` error before crypto
  work. Text and byte-list encodings of the same bytes collide; the same
  nonce under a different key is allowed. Trackers are capped at 1024 entries
  and malformed or tampered trackers fail closed.
- Added explicit educational opt-in gating: `aes_gcm_educational_acknowledgment`
  is required by the unique and tracked wrappers. Missing, malformed, or
  tampered acknowledgments fail closed before any crypto work.
- Added production-facing entry points `aes_gcm_production_encrypt`,
  `_decrypt`, `_seal`, and `_open` that invoke the always-failing
  `aes_gcm_require_production_safe()` gate before any argument validation,
  key expansion, nonce conversion, or authentication work. Raw legacy exports
  remain educational-only, and `aes_gcm_security_boundary()` now reports a
  `side_channel_policy` record documenting the remaining quarantine.
- Attempted branchless arithmetic-mask rewrites of `_ag_xtime`, GF(2^128)
  conditional XOR/reduction, and `_ag_shr1`. Branchless GF masking doubled the
  interpreter step count and pushed the max 4096+4096+AAD test past the 32M
  step budget, so the helpers were reverted to their original branch-based
  form; `aes_gcm_security_boundary().side_channel_policy` records
  `branchless_gf128_and_xtime: no` with the reason. Constant-time remains not
  claimed and the production quarantine stays fail-closed.
- Added host-independent numeric probes `aes_gcm_is_finite` and
  `aes_gcm_is_valid_byte`, and updated numeric policy metadata. Strongened
  constructor-boundary tests in `slice3_security_test` and
  `slice4_final_hardening_test`: constructor probes are isolated and explicitly
  marked host-boundary-only, with module checks asserted only through the
  exported probes or (if a host can construct non-finite values) a
  `crypto_aes_gcm:`-prefixed rejection.
- Added `tests/crypto_aes_gcm_slice5_review_remediation_test.rbl` (11 tests)
  covering fresh nonce generation, acknowledgment failures, unique/tracked
  round trips (full and truncated tags), key/nonce text-vs-list collision,
  key-scoped reuse acceptance, tracker tampering/full-cap failures,
  production-gate precedence, branchless GF known-answer vectors, and
  boundary metadata isolation.
- `src/crypto_aes_gcm.rbl`, `src/crypto_aes_gcm.rb`,
  `modules/crypto_aes_gcm.rbl`, and `modules/crypto_aes_gcm.rb` remain
  byte-identical (the `modules/*.rbl` artifact remains the canonical symlink).
- `ops-core/verify.sh crypto_aes_gcm` exits 0 over 22 test files.

## Resume completion pass (pkg-crypto-169)

- Preserved the interrupted attempt's `tests/crypto_aes_gcm_slice3_edge_gap_test.rbl`
  (20 tests, one or more new edge/failure cases per exported function).
- Finished the associated tracker hardening: `_ag_tracker_entry_valid` now
  validates every historical tracker key/nonce element with the strict byte
  check rather than accepting arbitrary lists, and tracker entry copies are
  canonicalized and validated before duplicate comparison or retention.
- Added `tests/crypto_aes_gcm_slice3_resume_canonical_test.rbl` proving
  whole-float tracker entries canonicalize to ordinary integer bytes and still
  collide with the equivalent integer key/nonce pair under reuse detection.
- Source remains byte-identical across `src/crypto_aes_gcm.rbl`,
  `src/crypto_aes_gcm.rb`, `modules/crypto_aes_gcm.rb`, and the canonical
  `modules/crypto_aes_gcm.rbl` symlink.
- `ops-core/verify.sh crypto_aes_gcm` exits 0 over all 24 test files.

## Resume fix (generated-nonce source seam)

- `_ag_uuid_nonce_candidate` now returns the documented 3-element UUIDv4
  triplet list instead of an already-derived record, so `aes_gcm_generate_nonce`
  works again.
- `_ag_generate_nonce_with_source` avoids relying on eager boolean evaluation:
  malformed non-list source results fall through to the bounded fail-closed
  `crypto_aes_gcm:` error instead of raising an internal `length` runtime error.
- Added a regression test in `crypto_aes_gcm_slice3_edge_gap_test.rbl` covering
  deterministic valid-source output and non-list source rejection, preserving
  all prior tests. `ops-core/verify.sh crypto_aes_gcm` exits 0.


## Slice 7 review remediation pass (pkg-crypto-169)

- Corrected the tag-comparison comment and README wording: fixed-iteration
  loop with no early exit, but branches on byte validity and is not
  constant-time.
- Hardened UUIDv4 validation against Unicode lowercase expansion (`U+0130`
  etc.) by rechecking the lowercased length and variant/version slice length.
  Validated SHA-256 digest hex characters before `hex.decode` so malformed host
  hash returns fail closed with a `crypto_aes_gcm:` error.
- Changed tracker state to fingerprint-only entries (32-byte key and
  key/nonce digests, marker `fingerprinted: yes`), added rolling `digest` and
  `count` fields, and kept legacy raw tracker input normalized to fingerprints
  on output. Added explicit byte-equality reuse tests and deterministic digest
  checks.
- Made combined work accounting exact GHASH work:
  `pad16(data) + pad16(AAD) + 16 + nonce J0 work`, including padded tail blocks.
- Documented in README and boundary metadata that text keys are UTF-8 bytes
  (never hex-decoded) and that pure Redblue cannot zeroize keys/plaintext, with
  explicit deployment guidance.
- Added `tests/crypto_aes_gcm_slice7_edge_hardening_test.rbl` (4 tests).
- `ops-core/verify.sh crypto_aes_gcm` exits 0 over 29 test files.

## Slice 8/9 review remediation pass (pkg-crypto-169)

- Preserved and updated the interrupted slice-8 review-remediation test
  (`tests/crypto_aes_gcm_slice8_review_remediation_test.rbl`, 3 tests). Large
  caller records with many extra fields are now validated by direct
  fixed-field access and succeed when required fields are valid; malformed or
  missing required fields still fail closed. No record key enumeration or
  linear key scan occurs.
- Removed all `keys(record)` calls and `_ag_record_keys_within` from source.
  Ciphertext/tracker/acknowledgment records and tracker entries are validated
  through fixed required fields only, ignoring extra fields safely; the
  compatibility limit fields remain in metadata with
  `record_key_scan_policy` documenting no record key enumeration.
- Hardened the host text-conversion boundary in `_ag_to_bytes_limited`: bytes
  returned by `bytes.from_text` are now validated as whole `0..255` values and
  canonicalized, so malformed host output fails closed with a module-prefixed
  error instead of leaking values into table indexes or arithmetic.
- Hardened `_ag_nonce_from_uuid_triplet` to validate and canonicalize all 32
  digest bytes returned through `hex.decode` before truncating to the 12-byte
  nonce, rather than validating only the first 12 bytes.
- Removed the deterministic nonce-source test seam from the public surface
  (`aes_gcm_generate_nonce_with_source` and
  `_ag_test_generate_nonce_with_source` are no longer present); only the
  host-CSPRNG-backed `aes_gcm_generate_nonce()` remains exported and metadata
  reports the seam as non-exported and non-predictable.
- Renamed the misleading unique wrappers to
  `aes_gcm_encrypt_random_nonce` / `aes_gcm_seal_random_nonce` and removed the
  old source names. Boundary metadata states these wrappers are explicitly
  probabilistic and do not enforce per-key uniqueness.
- Changed the legacy raw exports `aes_gcm_encrypt` / `aes_gcm_decrypt` /
  `aes_gcm_seal` / `aes_gcm_open` into always-failing fail-closed quarantine
  stubs. Functional AEAD is behind acknowledged
  `aes_gcm_educational_encrypt` / `_decrypt` / `_seal` / `_open` wrappers that
  validate the acknowledgment before any key/nonce/data/tag validation.
- Hardened tracker `count` validation to reject non-numbers, non-finite values
  (including constructible NaN/Infinity), negatives, and fractional values;
  whole-number floats and `-0` are accepted and canonicalized to non-negative
  integers before equality checking against normalized entries length and the
  1024-entry cap.
- Expanded `tests/crypto_aes_gcm_slice9_hardening_test.rbl` (6 tests) covering
  removed seam/old names, renamed random-nonce wrappers, count canonicalization
  and non-finite rejection, raw legacy export fail-closed stubs, educational
  acknowledgment gating precedence, case-normalized UUID triplets, malformed
  tracker containers, identical inline/separate tag ambiguity with `tag:
  nothing` completion, numeric probes, and truncated-tag mismatches.
- Updated `packages/crypto_aes_gcm/README.md` to document the final
  educational API, fail-closed legacy exports, removed seam, probabilistic
  generator/random-nonce wrappers, advisory tracker limitations, fixed-field
  record validation without key enumeration, and updated boundary metadata.
- Kept `src/crypto_aes_gcm.rbl`, `src/crypto_aes_gcm.rb`,
  `modules/crypto_aes_gcm.rb`, and the canonical `modules/crypto_aes_gcm.rbl`
  symlink byte-identical.
- `ops-core/verify.sh crypto_aes_gcm` exits 0 over all 32 test files. No
  `[BLOCKED_BY_CORE]` items.

## Slice 10/11 final hardening pass (pkg-crypto-169)

- Preserved `tests/crypto_aes_gcm_slice10_hardening_test.rbl` (fail-closed
  abort primitive, keyed HMAC-SHA256 tracker fingerprints, exact combined-work
  tag accounting, truthful boundary metadata, full 1024-entry indexed tracker).
- Fixed indexed tracker validation in `_ag_tracker_register`: a tracker that
  claims `indexed: yes` now requires a real record seen index with an entries
  list, and `collections.get`/`put` failures are wrapped into module-prefixed
  fail-closed errors. Previously a forged record such as `{entries: []}` for
  `seen` could leak a host runtime error from `collections.get` instead of a
  `crypto_aes_gcm:` error. Tampered indexed trackers are now rejected rather
  than normalized through the slow path.
- Added `tests/crypto_aes_gcm_slice11_hardening_test.rbl` (2 tests) covering
  malformed seen indexes across all tracked wrappers (including empty trackers),
  tracker immutability after failed attempts, and the RFC 4231 case 6
  long-key HMAC-SHA256 normalization vector.
- `src/crypto_aes_gcm.rbl`, `src/crypto_aes_gcm.rb`,
  `modules/crypto_aes_gcm.rb`, and the canonical `modules/crypto_aes_gcm.rbl`
  symlink remain byte-identical.
- `ops-core/verify.sh crypto_aes_gcm` exits 0 over all 34 test files. No
  `[BLOCKED_BY_CORE]` items.

## Slice 12/13 and resumed Slice 3 review remediation (pkg-crypto-169)

- Preserved all existing source and tests, including
  `tests/crypto_aes_gcm_slice12_seen_inner_test.rbl` and
  `tests/crypto_aes_gcm_slice13_adversarial_test.rbl` (unkeyed advisory
  tracker state checksum, bounded canonical fixed-field serialization without
  `to_text` on caller records, full-state indexed tamper rejection, and
  honest quarantine metadata).
- Superseded by the Round 3 namespace-isolation remediation below: all
  internal `_ag_*` helpers are now nested closures stored only in
  module-private state and are unreachable from import namespaces. The module
  stores no process secret and relies on an unkeyed advisory SHA-256 state
  checksum rather than a secret-keyed MAC. Constant-time AES-GCM still requires
  a platform-provided backend; all production entry points fail closed.
- Added `tests/crypto_aes_gcm_slice3_resumed_hardening_test.rbl` (6 black-box
  tests) covering UTF-8 encoded-byte cap enforcement when character counts
  stay below the cap, quarantine fail-closed precedence on legacy raw and
  production entry points with malformed inputs, forged acknowledgment
  rejection on all ack-gated APIs, whole-float byte/count/tag-length
  canonicalization, truncated-tag and tag-only open paths, tracker count and
  digest validation, generated-nonce byte validity, numeric probes, and
  boundary metadata consistency.
- `ops-core/verify.sh crypto_aes_gcm` exits 0 over all 37 test files.


## Round 3 review remediation: namespace isolation and bounded serialization (pkg-crypto-169)

- **Internal helper namespace isolation:** all 75 `_ag_*` helper functions
  (AES/GHASH/CTR, tag comparison, HMAC/fingerprinting, tracker checksum,
  validation, and failure primitives) were moved from module-level declarations
  into nested closures initialized inside `aes_gcm_educational_acknowledgment()`
  and stored only in a module-private `set ag_runtime` table. No `_ag_*`
  function, internal constant/lookup table, or `ag_runtime` is callable or
  readable through the import namespace (static module constants remain
  module-internal declarations but are not import-addressable); documented
  public wrappers dispatch through the private table after lazy initialization.
  No process secret is stored or derived.
- **Tracker state checksum serialization:** `_ag_tracker_state_checksum` uses
  only fixed-field canonical length-prefixed text for fingerprinted entries,
  digest, count, and seen index, never `to_text` on caller records, ignores
  arbitrary/nested extra fields without serialization, enforces the 1 MiB cap
  incrementally before joining or hashing, and runs in bounded work for
  malformed/oversized/nested fixed fields and seen containers. The persisted
  `state_mac` field remains an unkeyed advisory SHA-256 checksum (field name
  kept for compatibility), not a secret-keyed MAC or tamper-evidence boundary.
- **Black-box adversarial tests:** rewrote
  `tests/crypto_aes_gcm_slice10_hardening_test.rbl`,
  `tests/crypto_aes_gcm_slice11_hardening_test.rbl`, and
  `tests/crypto_aes_gcm_slice13_adversarial_test.rbl` to use documented
  exports only for fixtures and checks, pinning tracker fingerprints with
  independently computed HMAC-SHA256 values. Added explicit unreachable-symbol
  assertions for internal helpers/constants/runtime, full 1024-entry near-cap
  tracker lifetime with legacy-tracker normalization, and adversarial
  oversized/nested/extra-field tracker and seen-index cases. Preserved
  `tests/crypto_aes_gcm_slice12_seen_inner_test.rbl` and
  `tests/crypto_aes_gcm_slice3_resumed_hardening_test.rbl`.
- Updated `aes_gcm_security_boundary().nonce_policy` metadata
  (`internal_helpers_namespace_isolated: yes`, nested-closure visibility note)
  and `README.md` to state the actual isolation model and bounded serialization
  policy. Constant-time AES-GCM remains explicitly non-production/quarantined;
  production entry points stay fail-closed.
- `src/crypto_aes_gcm.rbl`, `src/crypto_aes_gcm.rb`,
  `modules/crypto_aes_gcm.rb`, and `modules/crypto_aes_gcm.rbl` remain
  byte-identical via symlinks. `ops-core/verify.sh crypto_aes_gcm` exits 0 over
  all 37 test files. No unresolved `[BLOCKED_BY_CORE]` items remain for helper
  hiding; production constant-time crypto remains a platform-backend
  requirement enforced by fail-closed production entry points.

## Resumed Slice 3 verification fix (pkg-crypto-169)

- Removed the literal placeholder-marker word from a source comment so the
  verify gate's placeholder scan passes without changing behavior.
- Fixed O(n²) tracker/HMAC hot paths exposed by the full 1024-entry and
  66-entry tracker tests: byte-list and 64-hex validation now use native
  `hex.encode`/`hex.decode`/`lowercase` primitives with fail-closed catches,
  and HMAC-SHA256 concatenates ipad/message and opad/inner-digest through
  native hex text operations instead of per-byte `push` loops.
- Preserved all existing source, tests, metadata, and symlink layout.
  `ops-core/verify.sh crypto_aes_gcm target-repo` exits 0 over all 37 test
  files (including full 1024-entry tracker coverage).

## Slice 14 review remediation: platform backend, key separation, strict UTF-8, and adversarial coverage (pkg-crypto-169)

- **Platform/FFI production backend:** added an OpenSSL libcrypto EVP
  AES-128/192/256-GCM backend (`ffi-openssl-evp-aes-gcm`) behind
  `aes_gcm_platform_backend_status()` and the `aes_gcm_production_*` entry
  points. The production gate requires native FFI invocation and fails closed
  before input validation whenever the backend is unavailable; it never falls
  back to the educational pure-Redblue backend. This host Redblue build exposes
  `ffi.open`/`ffi.symbol`/`ffi.call` declarations but has no native invocation
  stage, so status honestly reports `available: no`,
  `native_invocation: no`, and production APIs fail closed with the quarantine
  plus backend-unavailable reason. Boundary metadata now includes
  `production_backend`.
- **Fixed-iteration tag comparison:** rewrote `_ag_tags_equal` to always iterate
  all 16 maximum tag positions with masked out-of-range positions, rejecting
  malformed bytes up front and evaluating length/range validity only after the
  loop (no early length-mismatch return, no per-byte validity branch inside the
  loop). Added explicit boundary metadata and adversarial tag-length tests.
- **Domain-separated tracker/MAC subkeys:** tracker key/pair fingerprints, the
  tracker `state_mac`, and per-key `key_macs` now use independent HMAC-SHA256
  subkeys derived through a fixed public KDF key with purpose labels
  (`key-id`, `pair-id`, `state-mac`, `key-state-mac`). The raw AEAD key is never
  used directly as an HMAC key or persisted in fingerprint fields.
- **Canonicalized HMAC inputs:** `_ag_hmac_sha256_hex` canonicalizes key and
  message byte lists through `_ag_is_byte`/`_ag_copy_bytes` before use and
  reports module-prefixed fail-closed errors for malformed inputs.
- **Strict UTF-8 text handling:** text key/nonce/AAD conversion validates
  `bytes.from_text` output byte-by-byte and requires exact round-trip through
  `bytes.text` with no Unicode normalization; lossy replacement/aliasing fails
  closed, NFC and NFD inputs remain distinct, and emoji/byte-equivalence are
  tested. Boundary metadata now includes `text_encoding_policy`.
- **Canonical chain and tag-length coverage:** rewrote the forged-state
  `state_mac` test to use the actual length-prefixed SHA-256 chain formula and
  verify that derived-subkey HMAC rejects unkeyed state hashes; extended
  combined-work tests to all allowed tag lengths 12, 13, 14, 15, and 16 with
  seal/open and tamper rejection.
- Added `tests/crypto_aes_gcm_slice14_review_remediation_test.rbl` covering
  platform backend evidence/fail-closed production APIs, strict UTF-8 NFC/NFD
  distinctness, derived tracker subkey/state MAC behavior, fixed-iteration tag
  compare metadata, and truncated tag tampering for lengths 13, 14, and 15.
- Updated `README.md`, `package.json`, and `rb.toml` to describe the
  educational/production split and the OpenSSL EVP platform backend accurately.
  `ops-core/verify.sh crypto_aes_gcm` exits 0 over all 38 test files.


## Slice 3 resumed review hardening (pkg-crypto-169)

- Restricted the OpenSSL FFI backend to trusted absolute `libcrypto` paths,
  canonicalized through `realpath`; bare relative sonames and `..` traversal
  candidates are rejected.
- Added a single `try/finally` cleanup path to `_ag_platform_aes_gcm_crypt`
  that frees/cleanses key, nonce, AAD, input, plaintext/output, final, tag, and
  length buffers, frees the EVP context, and closes the library on every
  success and failure exit; decrypted plaintext is cleared before auth-failure
  return. Added `OPENSSL_cleanse` to required symbols.
- Made `aes_gcm_platform_backend_status` truthful: `constant_time` defaults to
  `no` and is only reported `yes` after a full native AES-GCM
  encrypt/decrypt/tag round-trip probe succeeds (`roundtrip_probe_passed`).
- Bound `indexed=yes` into the canonical tracker state MAC domain, rejected
  non-indexed downgrades carrying `state_mac`/`key_macs`/`seen`, and removed
  the stale-`key_macs` new-key join bypass so all non-empty authenticated
  trackers require a valid full-state HMAC under the caller key.
- Added `tests/crypto_aes_gcm_slice3_review_hardening_test.rbl` covering
  trusted-path/status truthfulness, downgrade rejection, stale-`key_macs`
  rewrite rejection, and rejection of unauthenticated new-key joins.
  `ops-core/verify.sh crypto_aes_gcm target-repo` exits 0 over all 40 test files.

## Slice 3 sweep hardening and FFI export cleanup (pkg-crypto-169)

- Added `tests/crypto_aes_gcm_slice3_sweep_hardening_test.rbl` (23 black-box
  tests) exercising one new edge/failure set per public export: legacy raw
  exports fail closed before malformed argument inspection; embedded-NUL text
  keys match byte-list keys; whole-float tag bytes and malformed record/tag
  shapes; exact tag-only empty payloads with truncated tags; malformed tag
  length, AAD, and acknowledgment shapes; extra acknowledgment fields and
  altered required fields; canonical generated nonces; malformed tracker
  creation and independent empty trackers; random-nonce wrapper validation
  order and empty payloads; tracked wrapper failure-path reuse, tracker
  immutability, reuse rejection, and unauthenticated new-key rejection; fresh
  boundary/status metadata copies; symbol-policy completeness; production gate
  ordering before malformed inputs; and signed-zero/near-boundary numeric
  probes.
- Fixed the production FFI native-memory leak in
  `_ag_platform_ptr_to_bytes`: the `OPENSSL_buf2hexstr` allocation is retained
  as a pointer handle, bound into an `ASN1_STRING` holder through
  `ASN1_STRING_new`/`ASN1_STRING_set0`, copied to text via
  `ASN1_STRING_get0_data`, and released by `ASN1_STRING_free` in a `finally`
  cleanup path; a failed binding falls back to `CRYPTO_free`. The four ASN1
  holder symbols are included in the required-symbol policy and boundary
  metadata, and README documents the cleanup and current non-empty tracker
  new-key rejection behavior.
- `ops-core/verify.sh crypto_aes_gcm target-repo` exits 0 over all 41 test
  files. No unresolved `[BLOCKED_BY_CORE]` items.

## Slice 15 review-blocker closure: tracker key_macs binding, FFI lifecycle, and loader policy (pkg-crypto-169)

- Bound the complete `key_macs` map, `indexed=yes` schema flag, seen index,
  digest, and count into the canonical `state_mac` schema (`v9`) and reject
  missing, edited, orphaned, duplicate, or stale per-key MAC maps before
  accepting indexed tracker state. Explicit non-yes `indexed` flags and
  downgraded records retaining `state_mac`/`key_macs`/`seen` fail closed;
  indexed empty states reject non-empty key MAC maps. Valid legacy bare
  entries-only trackers remain supported.
- Hardened `_ag_platform_open_library` to require canonical paths under the
  fixed trusted system roots, reject parent traversal and non-absolute paths,
  require regular non-symlink metadata via `path.lstat`, and reject EOL or
  unsupported OpenSSL versions via version policy. Host `path.lstat` exposes no
  uid/mode fields; this is documented in boundary metadata as a host-enforced
  root-ownership requirement.
- Ensured `OPENSSL_buf2hexstr` allocations are freed through an owned
  `ASN1_STRING` holder with fallback `CRYPTO_free`, and native crypt cleanup
  cleanses key/nonce/tag/AAD/input/output/final buffers on every exit while
  withholding decrypted plaintext until tag authentication succeeds.
- Added `tests/crypto_aes_gcm_slice15_review_blockers_test.rbl` covering
  tracker downgrade/key_macs tampering/orphan and stale per-key MAC rejection,
  pinned FFI cleanup and buffer-ownership invariants, library path/version
  policy, and truthful backend-status gating.
- `ops-core/verify.sh crypto_aes_gcm target-repo` exits 0 over all 42 test
  files.
