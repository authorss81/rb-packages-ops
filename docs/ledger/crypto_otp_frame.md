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
- The safe-integer boundary is documented: counters allow
  `9007199254740991` inclusive, while numeric code values stop at
  `9007199254740990`.

Tests:

- `crypto_otp_frame_hardening_test.rb` adds numeric-batch versus reversed-secret
  dispatch coverage (including the explicit wrappers), non-canonical base32 URI
  rejection, oversized base32 secret/label rejection, whitespace-cap enforcement
  for `format_code`, and rejection of extra numeric-window arguments.
- `crypto_otp_frame_edge_test.rbl` adds TOTP `algo`/`algorithm` record coverage.

Verification after this hardening: 43 original tests, 24 hardening tests, and 25
edge tests pass, and the delta gate exits 0 with 3 test files.
