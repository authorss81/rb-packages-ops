# media_gif_lzw — GIF Variable-Width LZW Codec

Package: `packages/media_gif_lzw` (pkg-media-118)
Concept id: `media_media_gif_lzw`

## Implementation

Canonical source: `src/media_gif_lzw.rbl`; `src/media_gif_lzw.rb` is a
byte-for-byte synchronized `.rb` mirror for compatibility. Both the
package-local and repository-root `modules/` trees expose the module through
`.rbl` and `.rb` symlinks; `package.json` and `rb.toml` point at the canonical
`.rbl` entry.

Exports:

- `validate_min_code_size(value)` / `validate_min_code_size(value, strict)`
  accepts whole numbers from 2 through 8 and, in strict mode, raises an
  explicit `media_gif_lzw:` error for every other value.
- `code_width(value, min_code_size)` reports the initial width or the width
  required by a next dictionary code, clamped at twelve bits.
- `reset_dictionary(min_code_size, mode)` returns the clear/end codes, next
  code, width, overflow boundary, literal reverse table, and transition cache;
  unknown records and modes outside `encode`/`decode`/`both` are rejected.
- `lzw_encode(indices, min_code_size, options)` emits a clear code before the
  first data code, grows codes up to twelve bits, emits a clear code when the
  dictionary fills, and flushes a final end-of-information code.
- `lzw_decode(data, min_code_size, options)` and
  `lzw_decode_codes(codes, min_code_size, options)` enforce the initial clear
  code, the current code width, the twelve-bit ceiling, the end-of-information
  code, and dictionary reset on every clear.

Invalid minimum code sizes, codes wider than the current width, truncated
bitstreams, data before the initial clear code, over-wide or out-of-dictionary
codes, malformed bytes, and resource-limit overruns raise catchable
`media_gif_lzw:` errors instead of panicking. Decoding defaults bound input,
code count, and output so an expansion bomb fails with a package error before
the VM step budget is exhausted.

## Tests

- `tests/media_gif_lzw_test.rbl` — canonical suite copied from the preserved
  original (35 tests).
- `tests/media_gif_lzw_edge_cases_test.rbl` — canonical edge suite (9 tests):
  per-minimum-size dictionary records, empty clear/end streams, codes beyond
  the next available entry, unterminated unpacked streams, repeated dictionary
  overflow at the two-bit alphabet, mid-stream clear resets, decimal or
  fractional minimum-size rejection, a frozen twelve-bit ceiling with a later
  clear reset, and rejection of an unreachable next-slot data code.
- `tests/media_gif_lzw_hardening_test.rbl` — canonical hardening suite
  (16 tests) covering default decode/encode limits, strict option validation,
  record field validation, text-vs-code rejection, reset mode validation, final
  partial-byte limits, and UTF-8 byte-limit prechecks.
Duplicate `.rb` test copies were removed so the canonical `.rbl` suites are
the single source of test truth.

All suites pass with `rb test`. `ops-core/verify.sh media_gif_lzw` iterates the
`.rbl` suites and exits 0.

No `[BLOCKED_BY_CORE]` items.

## Attribution

The algorithm follows the GIF89a specification, Appendix F, and the
BSD-3-Clause Go `compress/lzw` package recorded in `rb.toml`. This package is
an original pure Redblue implementation with no copied upstream source, native
shims, or FFI.
