# media_ebml_varint — delivery ledger

Package: `packages/media_ebml_varint` (pkg-media-122)
Concept: `media_media_ebml_varint`
Canonical source: `src/media_ebml_varint.rbl`
Tests: `tests/media_ebml_varint_test.rbl`

## Scope

Implemented pure-Redblue EBML Variable-Size Integers for Element IDs and
Element Data Sizes. No C/Rust FFI, shim, stub, or placeholder was added. The
package-local and repository-root `modules/` trees expose the module through
`.rbl` symlinks.

## Public API

- `read_vint(data, offset, options)` — marker-stripped size value
- `read_vint_at(data, offset, options)` — size value record with width,
  offsets, raw value, unknown flag, and minimal flag
- `write_vint(value, width)` — shortest known size by default, exact width when
  requested
- `write_unknown_size(width)` — all-ones sentinel helper
- `read_element_id(data, offset)` / `read_element_id_at(...)` — marker-retaining
  Element ID decode
- `read_uint(data, offset, length)` — big-endian unsigned integer up to 64 bits
- `is_unknown_size(value, width)` — sentinel predicate for bytes, numbers,
  decimals, and decoded records

## Verification

`rb test packages/media_ebml_varint/tests/media_ebml_varint_test.rbl` passes all
27 tests, and `tests/media_ebml_varint_hardening_test.rbl` adds 7 more. Coverage
includes one-byte through eight-byte round-trips (including the six- and
seven-byte widths), the 56-bit known-size boundary, the all-ones unknown-size
sentinel at every width, marker-retaining element IDs (including eight-byte IDs
and reserved all-zero/all-one payloads), big-endian unsigned integers, offsets,
text coercion for values and offsets, truncation at offset boundaries, zero
markers, over-wide writes, strict/lenient non-minimal options, padded six- and
seven-byte sizes, explicit widths that would otherwise emit the reserved
sentinel, explicit widths that overflow their capacity, unsigned integers wider
than eight bytes, invalid bytes, and reserved element IDs.

The required `ops-core/verify.sh media_ebml_varint` gate is run from the ops
workspace with the target repository path. No core blocker was encountered, so
no `[BLOCKED_BY_CORE]` entry is required.
