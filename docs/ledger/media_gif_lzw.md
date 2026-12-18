# media_gif_lzw — GIF Variable-Width LZW Codec

Package: `packages/media_gif_lzw` (pkg-media-118)
Concept id: `media_media_gif_lzw`

## Implementation

Canonical source: `src/media_gif_lzw.rbl`; `src/media_gif_lzw.rb` is a
symlink to the canonical `.rbl` file for `.rb` compatibility, and the
package-local and repository-root `modules/` trees expose the module through
`.rbl` and `.rb` symlinks. There is no duplicated codec source. `package.json`
and `rb.toml` point at the canonical `.rbl` entry.

Exports:

- `validate_min_code_size(value)` / `validate_min_code_size(value, strict)`
  accepts whole numbers from 2 through 8 and, in strict mode, raises an
  explicit `media_gif_lzw:` error for every other value.
- `code_width(value, min_code_size)` reports the initial width or the width
  required by a next dictionary code, clamped at twelve bits. Record and
  positional forms share the same domain: grown next codes are `clear+2`
  through 4096 inclusive, 4097 is rejected, and contradictory width/minimum/
  collection states are rejected.
- `reset_dictionary(min_code_size, mode)` returns the clear/end codes, next
  code, width, overflow boundary, literal reverse table, and transition cache;
  unknown records and modes outside `encode`/`decode`/`both` are rejected.
- `lzw_encode(indices, min_code_size, options)` emits a clear code before the
  first data code, grows codes up to twelve bits, emits a clear code when the
  dictionary fills, and flushes a final end-of-information code.
- `lzw_decode(data, min_code_size, options)` and
  `lzw_decode_codes(codes, min_code_size, options)` enforce the current code
  width, the twelve-bit ceiling, the end-of-information code, and dictionary
  reset on every clear. Strict mode (the default) requires an initial clear
  code, ignores leftover padding bits in the final EOI byte per GIF89a Appendix
  F, and rejects extra trailing bytes or codes. Non-strict mode tolerates a
  missing initial clear and ignores trailing data. Record inputs reject mixed
  `codes`/`data`/`bytes` sources and reinterpretation of `data`/`bytes` as
  unpacked with `unpacked: yes`.

Invalid minimum code sizes, codes wider than the current width, truncated
bitstreams, data before the initial clear code in strict mode, over-wide or
out-of-dictionary codes, malformed bytes, and resource-limit overruns raise
catchable `media_gif_lzw:` errors instead of panicking. `_mg_fail` ends in an
unconditional fail-closed runtime error in addition to `assert(no, ...)` so
disabled assertions cannot turn validation failures into silent success.
Decoding defaults are a `max_output` of 262,144 symbols, a packed `max_input`
of 397,312 bytes (`262,144 * 12/8 + 4,096`), and an unpacked `max_input` of
266,240 codes (`262,144 + 4,096`). The derived `max_codes` budget is the larger
of output plus control-code headroom and the input code capacity, with an
explicit `max_codes` inclusive. These defaults admit full 512x512 frames and
clear-code floods while a crafted expansion bomb fails with a package error
before the VM step budget is exhausted. Numeric control-code comparisons use
numeric equality rather than relying on loose `is` identity.

## Tests

All canonical `.rbl` suites pass with `rb test` (112 tests total):

- `tests/media_gif_lzw_test.rbl` — original preserved suite (35 tests),
  including strict default/trailing-data behavior and positional `code_width`
  validation.
- `tests/media_gif_lzw_acceptance_test.rbl` — acceptance coverage (6 tests).
- `tests/media_gif_lzw_boundary_test.rbl` — explicit boundary acceptance
  (4 tests).
- `tests/media_gif_lzw_boundary_errors_test.rbl` — default envelope boundary
  and clear-flood step-budget coverage (8 tests), including 397,312/397,313-byte
  packed input, 262,144-byte all-clear flood, and exact default output.
- `tests/media_gif_lzw_coverage_test.rbl` — entry-point error behavior and
  final-byte padding/trailing-byte coverage (6 tests).
- `tests/media_gif_lzw_edge_cases_test.rbl` — minimum-size range, dictionary
  overflow, frozen ceiling, and malformed code streams (9 tests).
- `tests/media_gif_lzw_hardening_test.rbl` — default limits, option/record key
  validation, full-frame round-trip, width boundaries, and NUL/UTF-8 handling
  (26 tests).
- `tests/media_gif_lzw_regression_test.rbl` — grown-width records, 4097
  rejection, reset isolation, alias options, and overflow regressions (7 tests).
- `tests/media_gif_lzw_review_fixes_test.rbl` — adversarial review round 1
  fixes: GIF89a padding/strict clear behavior, `code_width` 4096 bound,
  record/option confusion, removed internal `_mg_read_code`/`validated`
  surface, independent reset tables, numeric control-code equality, and `codes` overload handling (11 tests).

Tests assert error behavior (catching `Runtime` plus valid/invalid boundaries)
rather than message substrings. Duplicate `.rb` test copies were removed so
the canonical `.rbl` suites are the single source of test truth.

`ops-core/verify.sh media_gif_lzw` iterates the `.rbl` suites and exits 0.

No `[BLOCKED_BY_CORE]` items.

## Attribution

The algorithm follows the GIF89a specification, Appendix F, and the
BSD-3-Clause Go `compress/lzw` package recorded in `rb.toml`. This package is
an original pure Redblue implementation with no copied upstream source, native
shims, or FFI.
