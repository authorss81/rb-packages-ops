# data_base64_codec — Slice 3 Hardening Ledger

Package: `packages/data_base64_codec` (pkg-data-302)
Concept: `data_data_base64_codec`

Scope: Slice 3 hardening for edge cases, malformed inputs, RFC 4648
specification compliance, and bounded stress testing. All existing public APIs
(`base64_encode`, `base64_encode_url_safe`, `base64_decode`,
`base64_decode_url_safe`, `base64_is_valid`, `base64_encoded_len`) and every
previously delivered test file are preserved unchanged. The package remains
pure Redblue with no FFI, native shims, external processes, placeholders, or
TODO markers.

## Source status

The existing `src/data_base64_codec.rb` implementation already contains the
hardening behavior required for this slice: explicit whole-number and finite
number validation, byte-range checks, canonical padding and trailing-bit
validation, strict alphabet separation, typed error prefixes, output-mode
validation, UTF-8 text-mode checking, and bounded input caps. No behavioral
source change was required, so the working module is intentionally preserved
byte-for-byte.

## New Slice 3 tests

- `tests/data_base64_codec_slice3_spec_test.rbl` (6 tests):
  - Canonical trailing-bit enforcement for every final URL-safe symbol in both
    two-character and three-character final groups, padded and unpadded.
  - Exhaustive decoding of all 4,096 canonical URL-safe two-symbol groups,
    including rejection of every non-canonical second symbol.
  - URL-safe padding-count matrix across body lengths 0 through 16.
  - Padding placement rejection in both alphabets, including interior padding,
    repeated padding, and missing padding.
  - Exhaustive rejection of every ASCII byte outside the URL-safe alphabet at
    five insertion points in a valid payload.
  - RFC 4648 vectors checked in both padded and unpadded forms and both
    alphabets.
- `tests/data_base64_codec_slice3_edge_test.rbl` (8 tests):
  - Integral-float byte values and byte counts, including `-0.0`.
  - Encoder non-mutation of list input across all four encode variants.
  - Control, NUL, C1, and Unicode-space rejection at every payload position in
    both alphabets.
  - `base64_is_valid` never raising for hostile values, variants, NaN/infinity
    paths, records, and nested lists.
  - Catchable, `data_base64_codec:`-prefixed error contracts with recovery for
    both encoders and decoders.
  - NUL, control, and multibyte text round trips through byte output.
  - Case-insensitive, whitespace-trimmed mode, padding, and variant aliases.
  - Size-cap enforcement with no partial output and valid work after rejection.
- `tests/data_base64_codec_slice3_stress_test.rbl` (4 tests):
  - 131,072-byte deterministic payload round trips through padded/unpadded
    standard and URL-safe forms plus encoded-length parity.
  - 400-sample deterministic pseudorandom corpus with lengths up to 255 bytes,
    validating encoded output and all four decode paths.
  - 20,000-character multibyte text stress round trips through text mode.
  - Boundary payload lengths around three-byte groups (4080 through 4100).

## Verification

- `ops-core/verify.sh data_base64_codec`: exit 0, all 6 test files passing.
- Existing suites unchanged and passing:
  - `tests/data_base64_codec_test.rb`: 29/29.
  - `tests/data_base64_codec_hardening_test.rbl`: 14/14.
  - `tests/data_base64_codec_test.rbl`: 10/10.
- New suites passing:
  - `tests/data_base64_codec_slice3_spec_test.rbl`: 6/6.
  - `tests/data_base64_codec_slice3_edge_test.rbl`: 8/8.
  - `tests/data_base64_codec_slice3_stress_test.rbl`: 4/4.

No `[BLOCKED_BY_CORE]` issues were encountered.
