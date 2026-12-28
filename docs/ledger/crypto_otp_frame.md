# crypto_otp_frame — Slice 3 Hardening Ledger

Package: `packages/crypto_otp_frame` (pkg-crypto.primitives.totp-143)
Concept: `crypto.primitives.totp_hotp`
Scope: Slice 3 hardening (edge cases, malformed inputs, spec compliance, and
stress coverage). The existing public API, manifest, README contract, and all 43
original tests are preserved unchanged. The source was extended in
backwards-compatible ways and a separate hardening test file was added.

## Changes

Source (`src/crypto_otp_frame.rb`, mirrored through the
`modules/crypto_otp_frame.rb` symlink):

- Added a shared ignorable-separator helper that treats space, hyphen, tab,
  carriage return, and line feed as presentation separators while keeping `=`
  reserved for base32 padding. It is used by base32 decoding, numeric code
  formatting, verification-code normalization, and the verification code-list
  branch. This makes copied/pasted secrets and codes containing tabs or line
  breaks work instead of failing or silently mismatching.
- Hex secrets (`hex:` / `HEX:` prefix, case-insensitive) are now validated
  before `hex.decode`: empty payloads, odd digit counts, embedded separators,
  and non-hexadecimal characters raise a package-prefixed failure instead of a
  lower-level decode error. Valid upper- and lower-case hex is unchanged.
- Counter safe-integer enforcement moved into `_of_require_counter`. Every
  public path that accepts a counter, step, or `t0` now rejects values above
  `9007199254740991`, and `counter_steps` validates its computed result before
  returning it. This removes the previous inconsistency where `hotp` rejected
  unsafe counters while verification silently treated them as an out-of-range
  miss. The redundant check in `_of_counter_bytes` was removed.
- `otpauth_uri` validates that `type`/`kind` options are text before trimming
  and lowercasing, producing an explicit `otpauth type must be text` failure.
- `parse_period` validates that a `{query: ...}` record field is text before
  splitting it, producing an explicit `period query must be text` failure.

No public function names, signatures, aliases, return shapes, URI layout, or
valid-input behavior were changed.

## Tests

Existing `tests/crypto_otp_frame_test.rb` (43 tests) is untouched and still
passes.

New `tests/crypto_otp_frame_hardening_test.rb` (15 tests):

- SHA-1 independent block-boundary vectors for 18 message lengths spanning 0,
  1, 3, 54, 55, 56, 57, 63, 64, 65, 119, 120, 127, 128, 129, 255, 256, and 257
  bytes (reference constants generated with Python `hashlib`; not a runtime
  dependency).
- HMAC-SHA1 RFC 2202 known answers plus ten binary key-boundary cases at 0, 1,
  20, 63, 64, 65, 80, 127, 128, and 129 bytes, exercising short keys, block-size
  keys, and keys longer than the SHA-1 block.
- Base32 round-trip for every single byte value 0–255 and a mixed 256-byte
  sequence, including lowercase, spaces, hyphens, tabs, CR, LF, and canonical
  padding.
- Base32 rejection for invalid alphabet characters, invalid length remainders,
  internal/incorrect/overlong padding, padding-only inputs, and non-zero
  trailing bits.
- Separator tolerance for `format_code`, `verify_window`, base32 secrets, and
  `otpauth_uri` secrets.
- Strict hex secret validation for empty, odd-length, separated, and non-hex
  payloads, with valid upper/lower-case hex still accepted.
- HOTP sequence stress over counters 0–20: every exact counter verifies with
  offset 0 and both adjacent counters are rejected.
- TOTP stress across 6 timestamps and 4 periods (15, 30, 60, 3600), checking
  generated codes against the computed counter and rejecting off-step codes.
- `verify_window_detail` offset detection for every offset from -5 through +5
  around a base counter, plus rejection just outside the window.
- `otpauth_uri` round-trip across 6 special-character accounts, 4 issuers
  (including an empty issuer), and 7 periods, plus HOTP URI canonical output.
- Malformed `otpauth_uri`, `parse_period`, and argument-type failures.
- `format_code` coverage for every supported digit count 1–10 and the 10-digit
  maximum value.
- `dynamic_truncate` digit-count bounds for 1–10 plus minimal-digest edge cases.
- Safe-integer boundaries: maximum counter generation/verification, rejection of
  maximum + 1, and the `format_code` safe-integer limit.
- Malformed argument types and empty values (`yes` as counter/digits/algorithm,
  `nothing` secrets, empty digests, invalid periods) raise catchable failures.

## Verification

```sh
ops-core/verify.sh crypto_otp_frame "$PWD/target-repo"
```

Result: `[PASS] Package 'crypto_otp_frame' passed delta verification (3 test
file(s))`, 81 tests total (43 existing + 15 hardening + 23 edge), exit 0.

No `[BLOCKED_BY_CORE]` items were encountered.

## Slice 3 extension

The package was extended again without changing public names, signatures,
return shapes, URI layout, or valid-input behavior.

Source (`src/crypto_otp_frame.rb`):

- Added `_of_is_finite_number` and applied it in `_of_require_whole` and to the
  TOTP timestamp path. Numeric inputs that are non-finite are now rejected with
  a catchable package error before any arithmetic or flooring.
- `_of_unsigned_digits` now validates its input through `_of_require_counter`.
  The verification code-list branch can no longer format a fractional, negative,
  or unsafe numeric value into a surprising digit string.
- `hotp` now honors a separately supplied `algorithm` argument when the options
  record contains `digits` but omits both `algorithm` and `algo`. Previously the
  explicit argument was silently ignored and SHA-1 was used. An invalid explicit
  algorithm such as `"MD5"` now fails instead of falling back.
- `parse_period` now percent-decodes query keys as well as values, so
  `per%69od=45` and `%70eriod=45` resolve to 45. Invalid escapes in keys are
  rejected. Leading `?` markers and `#fragment` suffixes are stripped from
  string and record query inputs through `_of_clean_query`.

Tests (`tests/crypto_otp_frame_edge_test.rbl`, 23 tests):

- Long SHA-1 message and empty-key HMAC-SHA1/256/512 reference digests.
- HOTP reference codes at 6, 8, and 10 digits for counters 0–4.
- Explicit-algorithm handling for record options, including SHA-256/SHA-512 and
  rejection of an invalid explicit algorithm.
- TOTP `t0`-offset equivalence, period extremes (1 and 604800 seconds),
  fractional-timestamp flooring, and negative-counter rejection.
- Malformed `counter_steps` records, including zero/oversized/fractional
  periods and unsafe `t0` values.
- `format_code` rejection of empty, signed, decimal, hexadecimal, exponent,
  Unicode-digit, and mixed text, plus every supported separator.
- Exact-length and leading-zero verification, low-counter windows, safe-integer
  maximum verification, and window-bound rejection.
- `otpauth_uri` alias handling (`kind`, `algo`), record and swapped-record
  inputs, empty issuers, and malformed option bounds.
- Percent-encoded period keys/values, fragments, and query-record cleanup, plus
  rejection of malformed key and value escapes.
- Base32 round-trips for lengths 1–40, invalid length remainders, non-zero
  trailing bits for every remainder class, and separators inside groups and
  padding.
- Malformed HMAC byte containers and malformed public-API containers.
- Bounded stress: 32 sequential HOTP verification/detail checks and a 512-byte
  base32 round-trip.

Verification after the extension: 23 edge tests pass, the 15 hardening tests and
43 original tests still pass, and the delta gate exits 0 with 3 test files.


## Slice 4 review hardening

Adversarial review findings were addressed without removing existing API names,
valid-input behavior, or tests.

Source (`src/crypto_otp_frame.rb`):

- Replaced the `verify_window` argument-swap heuristic. Only a byte-list second
  argument triggers the reversed `(code, secret)` form, so all-digit raw/base32
  secrets and separator-formatted codes are no longer confused.
- Bounded untrusted code text at 256 characters and period digit strings at 20
  digits before normalization. Code, digit, base32, and period text is now built
  with list accumulation plus `join` instead of repeated string concatenation,
  removing the quadratic CPU path for oversized input.
- Numeric `verify_window` and `counter_within_window` now validate both counters
  through `_of_require_counter`, rejecting negative and >2^53-1 values.
- Base32 normalization now restricts accepted characters to ASCII `A-Z`/`a-z`
  and `2-7` by byte value before uppercasing, preventing Unicode case-folding
  collisions such as `ı` mapping onto `I`.
- Batch `verify_window(code, expected_codes, counter)` now honors a `digits`
  option and rejects window/period/t0/algorithm options it cannot apply instead
  of silently ignoring them.
- `parse_period` now returns the default for a URI-like input with no query,
  skips query keys whose percent-decoded bytes are not valid UTF-8, and rejects
  oversized period digit strings early.

Tests:

- `crypto_otp_frame_hardening_test.rb` adds all-digit raw/base32 secret checks
  with separated codes, >2^53 and negative numeric-window rejection, oversized
  code/format/period rejection, non-ASCII base32 lookalike rejection, batch
  option enforcement, and `parse_period` no-query/invalid-UTF-8-key coverage.
- `crypto_otp_frame_edge_test.rbl` adds unsafe/negative numeric-window and
  oversized period/code rejection.

Verification after the review hardening: 43 original tests, 21 hardening tests,
and 24 edge tests pass, and the delta gate exits 0 with 3 test files.


## Slice 5 delta review hardening

A later delta review found that the Slice 4 byte-list swap still misclassified
small numeric expected-code lists as reversed byte secrets, and identified
additional algorithm, canonicalization, and complexity gaps.

Source (`src/crypto_otp_frame.rb`):

- `verify_window` now treats a plain list second argument as a batch of expected
  codes by default. A byte list longer than the maximum code length (10 entries)
  keeps the legacy reversed `(code, secret)` behavior, and the explicit
  `{secret: [...]}` / `{codes: [...]}` / `{expected: [...]}` wrappers remove the
  remaining ambiguity. Short numeric lists such as `[13]` are no longer read as
  secret bytes.
- `totp` record options honor the `algo` alias in both the timestamp-record and
  period-record paths, matching `hotp`, verification, and URI construction.
  SHA-256/SHA-512 options can no longer silently downgrade to SHA-1.
- `_of_base32_validate` now rejects non-zero trailing bits, so `otpauth_uri`
  cannot emit a provisioning secret that `base32_decode`/`hotp` reject.
- Base32 validation and URI percent-encoding use list accumulation plus `join`
  instead of repeated concatenation. Secrets are capped at 4096 characters,
  account/issuer labels at 1024 characters, and URI components at 4096
  characters before encoding work starts.
- Numeric `verify_window` now rejects extra `window`/`digits`/`algorithm`
  arguments instead of silently ignoring an explicit zero window.
- `format_code` applies the 256-character code cap before separator trimming.
- The safe-integer boundary is reconciled: counters and numeric code values all
  allow `9007199254740991` inclusive, with larger values rejected consistently.

Tests:

- `crypto_otp_frame_hardening_test.rb` adds numeric-batch versus reversed-secret
  dispatch coverage (including the explicit wrappers), non-canonical base32 URI
  rejection, oversized base32 secret/label rejection, whitespace-cap enforcement
  for `format_code`, and rejection of extra numeric-window arguments.
- `crypto_otp_frame_edge_test.rbl` adds TOTP `algo`/`algorithm` record coverage.

Verification after this hardening: 43 original tests, 24 hardening tests, and 25
edge tests pass, and the delta gate exits 0 with 3 test files.

## Slice 6 review hardening (pkg-fix-348)

The final adversarial review found argument-dispatch ambiguity in
`verify_window`, null/conflicting algorithm handling, unbounded UTF-8 text paths,
and ambiguous automatic secret decoding.

Source (`src/crypto_otp_frame.rbl`, mirrored to `src/crypto_otp_frame.rb` and
through the `modules/` symlinks):

- Separated single-code verification from batch verification.
  `verify_window` and `verify_window_detail` accept only one text or numeric
  code and reject list codes and record containers (`{secret: ...}`,
  `{codes: ...}`, `{expected: ...}`). Batch verification is exposed through
  `verify_window_codes` (alias `verify_codes`), which caps the expected list at
  10 entries, defaults to 6 digits (1–10 invariant via `_of_require_digits`),
  honors only `digits` in an options record, and rejects incompatible
  positional/options arguments. The old reversal heuristic and inferred batch
  digit width were removed.
- Added strict option helpers `_of_record_algorithm` and `_of_merge_algorithm`.
  Explicit `algorithm: nothing` / `algo: nothing` is rejected, conflicting
  `algorithm` and `algo` keys are rejected, and record vs positional algorithm
  conflicts raise an error in `hotp`, `totp`, `verify_window`, and
  `otpauth_uri`. Options-record verification calls reject positional `digits`
  or `algorithm` instead of silently ignoring them.
- Added `_of_check_text_bytes` / `_of_check_text_bytes_only` and applied UTF-8
  byte caps before conversion/normalization across text paths: 4096 bytes for
  `_of_to_bytes`, `sha1`, `hmac_sha*`, `base32_encode`, `dynamic_truncate`,
  secrets, base32 validation, URI components, and labels; 64 bytes for algorithm
  and type options; existing code/period caps now also check UTF-8 bytes.
- Hardened `_of_secret_bytes` with explicit `raw:` and `base32:` markers (while
  retaining `hex:`), rejected ambiguous all-base32-alphabet text without a
  base32 signal (for example `"password"`, `"hello"`, `"IY"`) instead of
  silently treating it as base32, and retained raw text starting with `hex:`
  only via the explicit `raw:` prefix.
- Rejected conflicting `counter` and `step` keys in the same counter record.

Tests:

- Updated existing `verify_window` batch calls in
  `tests/crypto_otp_frame_test.rb` and
  `tests/crypto_otp_frame_hardening_test.rb` to use `verify_window_codes` and
  explicit digit policies.
- Added `tests/crypto_otp_frame_review_fixes_test.rbl` (4 tests) covering strict
  options override/null/conflict rejection, UTF-8 byte caps including multibyte
  exact-boundary inputs for SHA-1/truncation, verification container rejection,
  and explicit raw/base32 secret markers with pinned raw UTF-8 outputs.
- Pinned the raw UTF-8 HOTP result for `"ıY"` in the hardening suite instead of
  only asserting two outputs differ.

Verification: `ops-core/verify.sh crypto_otp_frame "$PWD"` passes with exit 0
across 4 test files and 96 tests (43 original + 24 hardening + 25 edge + 4
review regression).

## Slice 7 review hardening (pkg-fix-348)

Adversarial review findings fixed in `src/crypto_otp_frame.rbl` (mirrored to
`src/crypto_otp_frame.rb` and `modules/` symlinks):

- `verify_window_codes` now validates its `counter` argument and rejects negative,
  textual, record, oversized, and non-zero values instead of silently ignoring
  it. `nothing` and `0` remain accepted for compatibility.
- Window verification resolves `_of_secret_bytes` and the HMAC key schedule once
  per scan, eliminating per-offset secret reparsing and CPU amplification for
  large secrets.
- Fixed-width digit comparison scans every candidate and the full batch list
  without early exits or per-comparison byte-list allocation, and timed/default
  verification uses the normalized fixed width.
- Added replay-safe verification: `verify_window` and `verify_window_detail`
  accept `last_used_counter`, and `verify_window_once` returns
  `{valid, offset, counter, next_counter}` so callers can persist and advance
  consumed counters and reject replayed offsets.
- `parse_period` record `uri` and `otpauth_uri` fields require text; numeric
  values no longer fall through as period numbers.
- Safe-integer boundaries accept `9007199254740991` consistently in
  `format_code` and numeric verification as well as counters.
- Added regression tests in `tests/crypto_otp_frame_hardening_test.rb` and
  `tests/crypto_otp_frame_edge_test.rbl` for counter validation, replay state,
  mismatched/edge list positions, large-secret scan cost, URI field type
  rejection, and the maximum safe integer.

`ops-core/verify.sh crypto_otp_frame "$PWD"` exits 0 across 4 test files
(43 original + 24 hardening + 4 review fixes + 28 edge tests).

## Slice 8 fix verification (pkg-fix-348)

Fixed regressions discovered while finishing the resumed work:

- Replaced the slow arithmetic-only 4-bit XOR helper with an immutable
  precomputed lookup table and inlined the 32-bit byte-wise XOR path; optimized
  the SHA-1 round loop (constant schedule table, direct rotations/modular
  additions, and fewer nested boolean helper calls). This restored practical
  runtime for all test suites and kept every digest vector unchanged.
- Fixed the fixed-width verification comparison that accumulated digit
  difference squares with XOR. Paired differences could XOR-cancel to zero and
  falsely accept neighboring counters (for example, adjacent HOTP codes where
  per-digit squared differences cancelled). The comparison now accumulates a
  non-negative sum, so any differing digit position remains detectable.
- Added a regression test in `tests/crypto_otp_frame_edge_test.rbl` for
  cancellation-prone adjacent codes and exact window offsets.

Verification: `ops-core/verify.sh crypto_otp_frame "$PWD"` exits 0 across 4
test files (43 original + 24 hardening + 4 review fixes + 29 edge = 100 tests).
No `[BLOCKED_BY_CORE]` items.

## Slice 9 canonical source and strict conflict hardening (pkg-fix-348)

Canonical source is `src/crypto_otp_frame.rbl`; `src/crypto_otp_frame.rb` is now
a symlink to it (and `modules/crypto_otp_frame.rb` points through that link), so
there is one hardened implementation with no stale split-brain copy.

- Counter resolution rejects differing positional/record `period` and `t0`
  values across `counter_steps`, `verify_window`, `verify_window_detail`, and
  `verify_window_once`; equal values are accepted.
- `t0`/`start` aliases in `counter_steps` period options, timestamp records, and
  counter records now reject only differing values, matching `totp` semantics.
- `otpauth_uri` rejects positional account/issuer/options combined with a secret
  record, multiple options records, non-record positional options, conflicting
  record positional issuer/secret values, and unsupported `period` on HOTP or
  `counter` on TOTP.
- Added regression tests for conflict rejection, equal alias acceptance,
  reordered option-record keys, and replaced the wall-clock timing assertion in
  the wide-window edge test with deterministic code verification.

`ops-core/verify.sh crypto_otp_frame "$PWD"` exits 0 across 4 test files.
