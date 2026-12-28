# data_crc32_checksum — Review Hardening Ledger

Package: `packages/data_crc32_checksum` (pkg-data-109)
Scope: review hardening. Existing public behavior and all 27 original tests are
preserved; new edge-case and bounded-stress coverage was added.

## Changes

Source (`src/data_crc32_checksum.rb`, mirrored through the
`modules/data_crc32_checksum.rb` symlink):

- Replaced `export all` with an explicit public export list; `_dcx_*` helpers
  are no longer callable from outside the module.
- Added a 32,768-byte per-call input cap checked before text conversion and
  before list scanning. Over-limit inputs raise the package-prefixed catchable
  error instead of reaching the VM step budget. Character length is checked
  before conversion; UTF-8 text is converted before the encoded byte length is
  checked, and the README now documents that ordering.
- List validation now walks the list in place and returns it unchanged for
  normal numeric bytes. Only lists containing whole `decimal` values are
  normalized, using `append` rather than quadratic `push` copying.
- Whole `decimal` byte values in `0..255` are accepted consistently with
  decimal initial checksums.
- `crc32_update(state, data, algorithm)` now validates and honors the third
  argument as an algorithm override instead of silently ignoring it. An
  override that changes the algorithm on a state that already contains data is
  rejected, so the old algorithm's finalized value can never be relabelled or
  mixed into the other algorithm.
- `crc32_hex` classifies both optional text arguments, so an output style and
  an algorithm may appear in either text position.
- Bare all-digit expected text is parsed as decimal only; bare text containing
  `a`-`f` remains hexadecimal, and `0x` forces hexadecimal. An all-digit
  hexadecimal checksum must therefore use the `0x` prefix. This removes the
  false positive where one expected string matched both a decimal and a
  hexadecimal candidate.
- Leading zeros are stripped before the decimal and hexadecimal length caps,
  so `"00000000000"` and `"0x000000000"` parse as zero.
- State `length` values are capped at the exact integer limit
  `9007199254740991` (2^53 - 1); adding another chunk that would exceed the
  cap is refused rather than silently losing integer precision.
- Unknown-algorithm errors no longer echo caller-supplied text, and over-long
  algorithm names are rejected before name matching.
- Added catalogue-style aliases such as `crc32_ieee`, `crc32/ieee`,
  `crc-32/iso-hdlc`, `crc32/iscsi`, and `crc-32c/iscsi`; matching remains
  case-insensitive.

## Tests

- `tests/data_crc32_checksum_test.rb` — existing 27 tests unchanged and
  passing, plus 2 added tests: RFC 3720 and standard 32-byte block vectors for
  both CRC families, and case-insensitive catalogue-style algorithm aliases.
- `tests/data_crc32_checksum_hardening_test.rb` — 13 tests covering decimal-only
  expected text with explicit `0x` hex, false-positive and false-negative
  regressions, UTF-8 round trips, leading-zero widths, decimal byte values,
  empty and non-empty state algorithm overrides, the safe-integer length cap,
  `crc32_hex` argument order, sanitized errors, and over-long algorithm names.
- `tests/data_crc32_checksum_stress_test.rb` — 5 tests covering in-limit list
  and text inputs within the step budget plus catchable over-limit list, text,
  and multibyte text after conversion, and streaming rejections.

## Verification

- `rb test` for all three files: 29 + 13 + 5 = 47/47 passing.
- `bash ops-core/verify.sh data_crc32_checksum` (run from the ops root): exit 0.
- `rb lint` passes for the source and all test files.

## Slice 2 hardening (pkg-data-238)

Slice 2 preserves every public API and all 47 existing tests. The canonical
source `src/data_crc32_checksum.rbl` and the compatibility source
`src/data_crc32_checksum.rb` remain byte-for-byte identical, pure Redblue with
no FFI, native shims, external processes, placeholders, or TODOs.

The existing source already contains the Slice 2 error-path and input-boundary
hardening: split type checks before numeric comparisons, strict byte and
algorithm validation, sanitized unknown-algorithm errors, a 32,768-byte
per-call cap, exact `2^53 - 1` state-length limits, duplicate option rejection,
and strict expected-checksum parsing. No production behavior was changed in
this slice.

New canonical `.rbl` coverage in
`tests/data_crc32_checksum_slice2_hardening_test.rbl` (15 tests):

- NUL, escape, Latin-1, and emoji specification vectors for both CRC families;
- zero-filled, descending, and all-256-byte lookup-table coverage, including
  per-byte streaming and hexadecimal verification;
- multi-byte UTF-8 streaming at every character boundary and a four-way split
  containing NUL and emoji bytes with exact state lengths;
- running-checksum composition through `crc32_hex` with style and algorithm in
  either optional text position, including exact decimal initials;
- whitespace, `0X`, leading-zero, decimal, numeric, and reversed-argument
  `crc32_verify` forms plus empty-input boundary expectations;
- a malformed-expectation matrix that never raises and never matches;
- exact decimal state metadata, missing-length records, and damaged values,
  lengths, algorithms, or missing record fields;
- 64-character algorithm names with surrounding whitespace and rejection at 65;
- one-shot argument permutations for `crc32_update`;
- expanded IEEE and Castagnoli catalogue aliases with case and whitespace
  normalization;
- duplicate algorithm and duplicate initial option rejection;
- malformed byte lists across every data-consuming API and decimal-byte
  equivalence;
- caller-list and streaming-state immutability;
- a 32,769-byte payload streamed across the one-shot cap for both algorithms.

Verification: `rb test` for all four files is 62/62 passing, and
`ops-core/verify.sh data_crc32_checksum` exits 0.

## Known limitation (non-blocking)

The 32,000,000-step VM budget remains a core limit for heavy linear hashing;
see `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` OOS-002. The package now fails
catchably at its explicit input cap rather than aborting mid-scan, and streaming
updates can process larger payloads in bounded chunks.
