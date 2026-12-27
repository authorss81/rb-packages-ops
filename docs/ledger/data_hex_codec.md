# data_hex_codec — Slice 2 Hardening Ledger

Package: `packages/data_hex_codec` (pkg-data-236)
Scope: edge cases, malformed inputs, RFC 4648 Base16 compliance, and stress
coverage. All original public APIs and the original 22-test `.rb` suite are
preserved unchanged.

## Changes

Source (`src/data_hex_codec.rbl`, with a byte-identical
`src/data_hex_codec.rb` compatibility mirror):

- Encoder style names now accept the `"on"` and `"off"` aliases in addition to
  the existing boolean and word spellings, matching the sibling base-codec
  packages. Existing style behavior is unchanged.
- Style and output-mode names are capped at 64 characters before trimming and
  case normalization, so arbitrary long option strings fail with the package
  error instead of being normalized.
- Decoders now compare the UTF-8 byte count against the character count before
  scanning nibbles. Every non-ASCII character is rejected deterministically,
  even when its byte length happens to be even or another non-ASCII sequence
  would otherwise align with digit pairs.
- Decoders and validators enforce the 16 MiB decoded-size limit explicitly in
  addition to the existing 32 MiB hexadecimal-character limit.
- Added `hex_is_valid_upper(value)`, the strict uppercase counterpart to
  `hex_is_valid`. It accepts digits and uppercase `A` through `F`, rejects
  lowercase letters, and is total over non-text values.

No existing function, signature, default, alphabet, return shape, or
valid-input behavior was removed or weakened. The compatibility `.rb` source is
kept byte-identical to the canonical `.rbl` source.

## Tests

- `tests/data_hex_codec_test.rb` — original 22 tests preserved and passing.
- `tests/data_hex_codec_test.rbl` — canonical byte-identical mirror of the
  original suite.
- `tests/data_hex_codec_hardening_test.rbl` — 15 tests covering:
  - the RFC 4648 Base16 reference vectors in both letter cases;
  - style aliases including `on`/`off`, whitespace, mixed case, and the
    64-character option boundary;
  - output-mode aliases and rejection of empty, overlong, and non-text modes;
  - the complete 256-byte canonical lowercase and uppercase tables;
  - accented, full-width, BOM, non-breaking-space, Greek, and emoji rejection;
  - every ASCII separator, control, punctuation, prefix, and whitespace
    variant at the high nibble, low nibble, and between pairs;
  - strict uppercase decoding and validation against every lowercase nibble;
  - byte-list boundaries and rejection of negative, fractional, decimal,
    boolean, string, `nothing`, record, and out-of-range values;
  - exact UTF-8 text encoding and decoding for NUL, controls, accented text,
    the euro sign, and emoji;
  - malformed UTF-8 rejection in text mode with byte-mode preservation of lone
    continuation bytes, overlong forms, surrogate encodings, and values above
    `U+10FFFF`;
  - validator totality over non-text values;
  - decimal, negative-zero, safe-integer, and malformed `hex_encoded_len`
    inputs;
  - encoder chunk boundaries at 0, 1, 2, 127, 128, 129, 255, 256, 257, 511,
    512, and 513 bytes;
  - mixed-case decoding at every nibble and exact decoded-length invariants.
- `tests/data_hex_codec_stress_test.rbl` — 6 tests covering:
  - a 16 KiB deterministic payload through both letter cases;
  - 4096-byte all-zero and all-`0xFF` runs;
  - repeated 256-byte tables and chunk/buffer boundary prefixes;
  - 8 KiB valid inputs with odd length, leading/trailing space, newline, NUL,
    and interior invalid-digit corruption rejected;
  - an 8 KiB mixed-case payload decoding to the canonical bytes;
  - large safe encoded-length arithmetic through `2^52 - 1`.

## Verification

```sh
rb test packages/data_hex_codec/tests/data_hex_codec_test.rb
rb test packages/data_hex_codec/tests/data_hex_codec_test.rbl
rb test packages/data_hex_codec/tests/data_hex_codec_hardening_test.rbl
rb test packages/data_hex_codec/tests/data_hex_codec_stress_test.rbl
ops-core/verify.sh data_hex_codec "$PWD"
```

Result: 65 tests total (22 original + 22 canonical mirror + 15 hardening + 6
stress), all passing; delta verification exits 0 over 4 test files. No
`[BLOCKED_BY_CORE]` items were encountered.

## Attribution

The alphabet, nibble order, and validation rules follow RFC 4648 Base16. The API
shape is modeled on Go `encoding/hex` (BSD-3-Clause), the Rust `hex` crate
(MIT/Apache-2.0), and Python `binascii` (PSF-2.0). The implementation remains
original pure Redblue with no FFI shims, native extensions, external processes,
or placeholders.

# data_hex_codec — Slice 3 Hardening Ledger

Package: `packages/data_hex_codec` (pkg-data-301)
Scope: additional edge cases, malformed inputs, spec-compliance checks, and
stress coverage. All Slice 2 APIs and all prior tests are preserved unchanged.

## Changes

Source (`src/data_hex_codec.rbl`, with a byte-identical
`src/data_hex_codec.rb` compatibility mirror):

- Added `hex_decoded_len(size)`, the exact inverse of `hex_encoded_len` for
  even non-negative whole-number character counts. Odd counts, negative and
  fractional values, non-numeric values, decimals that are not whole, and
  values beyond the safe integer range raise catchable errors.
- Added `hex_normalize(value)` and `hex_normalize_upper(value)`. Both validate
  the complete input with the existing decoder, then re-encode canonically, so
  mixed-case or uppercase input becomes canonical lowercase or uppercase
  without partial output on failure.
- Option names for encoder style and decoder output mode now reject any
  non-ASCII text before trimming. This prevents Unicode space characters or
  lookalike letters from being normalized into valid aliases.
- No existing function, signature, default, alphabet, return shape, or
  valid-input behavior was removed or weakened. The compatibility `.rb` source
  remains byte-identical to the canonical `.rbl` source.

## Tests

- `tests/data_hex_codec_slice3_hardening_test.rbl` — 10 tests covering:
  - `hex_decoded_len` exactness, decimal inputs, safe-integer boundary, and
    rejection of odd, negative, fractional, non-numeric, and oversized sizes;
  - `hex_normalize`/`hex_normalize_upper` aliases, canonical output,
    idempotence, and cross-normalization;
  - normalization rejection of odd length, non-hex digits, prefixes,
    whitespace, non-ASCII lookalikes, BOMs, emoji, and non-text values;
  - normalization of the complete 256-byte table from lower, upper, and mixed
    input;
  - encoded/decoded length inverses at 0, 1, 2, 127, 128, 256, 4096, 64 KiB,
    1 MiB, and 16 MiB boundaries;
  - rejection of every C0 ASCII control character and DEL at high nibble, low
    nibble, between pairs, and as a leading character;
  - the 64-character option boundary, ASCII tab/newline trimming, rejection of
    non-ASCII whitespace, and rejection of empty options;
  - precise error positions and categories for both nibble positions,
    lowercase in the uppercase decoder, odd decoded lengths, and normalization;
  - caller text/list immutability across encode, decode, and normalization;
  - a 20,000-byte deterministic payload through both cases, validators,
    normalization, decoded-length calculation, and round trips.

## Verification

`ops-core/verify.sh data_hex_codec "$PWD"` exits 0 across 7 test files
(90 tests total including the preserved original 22-test `.rb` suite). No
`[BLOCKED_BY_CORE]` items were encountered.

## Attribution

RFC 4648 Base16; API shape modeled on Go `encoding/hex` (BSD-3-Clause), the
Rust `hex` crate (MIT/Apache-2.0), and Python `binascii` (PSF-2.0). The
implementation remains original pure Redblue with no FFI, native extensions,
external processes, or placeholders.
