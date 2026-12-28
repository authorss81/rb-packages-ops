# media_mp4_box — Delivery Ledger

Package: `packages/media_mp4_box` (pkg-media-123)
Scope: implement a pure Redblue ISO base media file format (ISO BMFF) box
parser with 32-bit sizes, 64-bit largesize, size-zero boxes, uuid extended
types, full-box version/flags, boundary-safe nested child iteration, and strict
rejection of malformed or overrunning input.

## Implementation

Source (`src/media_mp4_box.rbl`, exposed through the package
`modules/media_mp4_box.rb` symlink and the repository root
`modules/media_mp4_box.rb` symlink):

- `parse_box_header(data, offset, parent_end)` reads the big-endian 32-bit size
  and four-byte type. A size of `1` selects the 64-bit `largesize` header; a
  size of `0` resolves to the end of the supplied parent or file. A `uuid`
  type consumes a 16-byte extended type after the size/type/largesize fields.
  The returned record reports `size`, `declared_size`, `largesize`,
  `header_size`, `header_end`, `payload_offset`, `payload_size`,
  `end_offset`/`next`, `total_size`, `type`, `type_hex`, `uuid`,
  `uuid_text`, `uses_largesize`, `extends_to_end`, and the payload bytes.
  Four-character codes are decoded as UTF-8 when possible and otherwise
  exposed as a stable `0x`-prefixed hex spelling (for example the QuickTime
  copyright type `0xA9 6E 61 6D` becomes `0xa96e616d`), so non-UTF-8 types do
  not abort parsing.
- `try_parse_box_header` returns a structured `ok: no` record instead of
  raising.
- `read_full_box(data, offset, parent_end)` parses the envelope and then reads
  the full-box `version` (1 byte) and `flags` (24-bit big-endian). It exposes
  `body`/`body_data`/`full_box_payload` for the bytes after the version/flags
  fields.
- `iter_boxes(data, offset, parent_end)` walks every sibling box in the range
  and stops at the parent boundary. It also accepts a parsed parent box record,
  in which case iteration is constrained to that parent's payload start and end
  offset. A record produced by `read_full_box` starts iteration at `body_offset`
  so the version/flags word is not mistaken for a child header. A child whose
  declared size overruns the parent raises an error.
- `box_type(value, offset)` reads a four-character type from text, a byte list,
  a raw box, or a parsed box record. Records describing a uuid box return
  `"uuid"`.
- `validate_box_size(size, header_size, parent_end, offset, strict)` returns
  `yes` or `no`. It rejects sizes below the header, sizes above the unsigned
  64-bit maximum, offset-plus-size overflow, and sizes that exceed the parent.
  A size-zero box is allowed only when the parent boundary still leaves room
  for its full header. `strict = yes` raises instead of returning `no`;
  `try_validate_box_size` returns a structured record.

All size arithmetic uses the Redblue arbitrary-precision `decimal` type so
64-bit values are compared exactly. Every byte read is checked against the
supplied buffer length and the effective parent limit, so malformed input can
never read past the buffer.

## Tests

`tests/media_mp4_box_test.rbl` — 31 tests covering:

- Standard 32-bit size box with exact header, payload, and end offsets.
- 64-bit largesize box with the 16-byte header.
- Size-zero box resolved against the file end and an explicit parent end.
- uuid box with all 16 extended type bytes and the canonical uuid text.
- Text buffers and options records as input.
- Full-box version/flags and body extraction, including empty bodies.
- Sibling and nested child iteration, sibling iteration from a parsed parent
  record, and an empty parent range.
- Rejection of sizes smaller than the standard, largesize, or uuid header.
- Rejection of truncated size/type, largesize, uuid, payload, and full-box
  version/flags fields.
- Rejection of boxes exceeding the file or an explicit parent boundary.
- Rejection of 64-bit offset-plus-size overflow.
- Rejection of a child overrunning its parent during `iter_boxes`.
- `box_type` for text, byte lists, raw boxes, offsets, and records, plus
  malformed input rejection.
- `validate_box_size` acceptance and rejection across standard, largesize,
  size-zero, parent-boundary, negative, fractional, string, missing, decimal
  u64 maximum, and u64-overflow cases.
- Record form, strict mode, and `try_validate_box_size`.
- Malformed offsets, out-of-range offsets, non-byte inputs, and non-integer
  byte values.
- Non-UTF-8 QuickTime four-character types decoded through the `0x` hex
  fallback with `type_hex` and `type_bytes` preserved.
- Combined 64-bit largesize plus uuid header, size-zero uuid boxes, uuid
  full boxes, nested iteration from a child record, whole-buffer iteration,
  trailing size-zero siblings, empty payload boxes, and exact unsigned 64-bit
  end-offset boundaries.

`tests/media_mp4_box_hardening_test.rbl` — 20 additional boundary tests:

- `validate_box_size` rejects size-zero boxes whose parent boundary leaves less
  room than the header, while still accepting an exact header's worth of room.
- Iteration from a `read_full_box` parent starts after version/flags and stays
  inside the parent body.
- Size-zero children consume the remainder of the parent and ignore any file
  tail beyond the declared parent end.
- Size-zero standard, largesize, and uuid boxes must contain their full header.
- Largesize boxes below the 16-byte (or 32-byte uuid) header are rejected while
  exact header sizes are accepted.
- Sibling iteration follows adjacent standard, largesize, and uuid boundaries.
- Iteration rejects undersized children, overrunning children, and truncated
  type fields inside a parent range.
- Declared sizes beyond a finite file are rejected by header parsing, full-box
  parsing, and iteration.
- `parse_box_header` and `read_full_box` accept a parsed child record as bounds,
  reading only that child's byte range.
- Full-box child iteration skips the version/flags word and stops at the parent
  end offset.
- Standard, largesize, and nested boxes are parsed and iterated correctly when
  they begin at a nonzero offset, with a file tail beyond the parent ignored.
- `box_type` uses the same non-UTF-8 hex fallback as header parsing for raw
  buffers, offsets, byte lists, records, and parsed box records.
- Iteration rejects largesize and uuid children whose declared size overruns
  the parent, including when the supplied parent limit reaches past the buffer.
- `box_type` rejects negative and fractional offsets without reading the buffer.
- `read_full_box` accepts a size-zero box while `parse_box_header` clamps an
  oversized parent limit to the buffer, keeping every read inside the input.
- Parent limits at or above the unsigned 64-bit maximum clamp to the supplied
  buffer for header parsing, iteration, and full-box parsing instead of
  overflowing the runtime index.
- A bare four-byte type supplied as text or a byte list is recognised with an
  explicit zero offset.
- `validate_box_size` rejects a parent end above the unsigned 64-bit maximum.
- Negative and fractional parent limits are rejected by parsing and iteration
  before any buffer read.

## Verification

- `rb test tests/media_mp4_box_test.rbl` from the package directory: 31/31
  passing, exit 0.
- `rb test tests/media_mp4_box_hardening_test.rbl` from the package directory:
  20/20 passing, exit 0.
- `bash ops-core/verify.sh media_mp4_box target-repo` from the ops repository
  root: `[PASS]`, exit 0.
- `rb lint` on the source and both test files: exit 0.
- No `[BLOCKED_BY_CORE]` items.

## Attribution

Wire-format behavior follows ISO/IEC 14496-12 and was cross-checked against
abema/go-mp4 (MIT), GPAC mp4box.js (BSD-3-Clause), and the Rust mp4 crate
(MIT). The implementation is original pure Redblue with no upstream source
code, FFI shims, or external processes.


## Review Hardening Follow-up (pkg-media-123)

- Removed full input-list copying in `_mmb_input`; parsing validates the caller
  buffer in place.
- `parse_box_header`: payloads up to 4096 bytes remain eager lists for
  compatibility; larger payloads expose `payload_view`/`payload_preview` with
  `payload_lazy: yes` and never copy the payload. Parsed records carry a
  distinct `source_data` original-buffer reference so
  `parse_box_header(parsed_record)`, `read_full_box`, and `iter_boxes`
  round-trip against the original bytes instead of the payload slice.
- `read_full_box`: large bodies use `body_view`/`body_preview`/`body_lazy`.
- `iter_boxes` is capped at 4096 boxes by default (explicit `max_boxes` up to
  4096); added `iter_boxes_page` with cursor/done/has_more for bounded
  streaming traversal.
- `payload_view`, `payload_slice`, and `slice_payload` provide lazy slicing
  helpers.
- FourCC decoding falls back to `0x...` hex for C0/C1/DEL control characters
  and Unicode line/paragraph separators; `box_type` record text is sanitized
  and error messages never interpolate raw control text.
- Numeric guards explicitly reject NaN/infinity; `validate_box_size` bounds
  header size to `u64` and minimum 8 bytes, and requires a `parent_end` for
  size-zero boxes.
- Added `tests/media_mp4_box_review_hardening_test.rbl` (10 tests) covering
  large lazy payloads/bodies, record round trips, control-character FourCCs,
  size-zero/header validation, non-finite arguments, multi-byte UTF-8 byte
  offsets, iteration caps, page streaming, and cursor/page-size validation.
- Updated `tests/media_mp4_box_edge_test.rbl` to reject unresolved
  `validate_box_size(0, 8)`.
- Verification: `bash ../ops-core/verify.sh media_mp4_box .` passes 5 test
  files (75 tests total), exit 0; `rb lint` clean.

## Resumed-Work Closure (pkg-media-123)

- Added `tests/media_mp4_box_resumed_closure_test.rbl` with 18 new tests, at
  least one fresh edge/failure case for every exported function:
  `parse_box_header`, `try_parse_box_header`, `read_full_box`, `iter_boxes`,
  `iter_boxes_page`, `create_iter_context`, `iter_context`,
  `release_iter_context`, `release_context`, `release_source_handle`,
  `payload_view`, `payload_slice`, `payload_page`, `slice_payload`, `box_type`
  (two cases), `validate_box_size`, and `try_validate_box_size`.
- New cases cover an empty exact-size largesize box, maximum version/flags,
  exact and zero iteration caps, zero page sizes, non-text owners/secrets,
  wrong-secret and non-record release calls, out-of-range payload slices and
  pages, streaming a full-box body view, trailing-box FourCC offsets,
  mismatched `type_hex`, size-zero text bounds at nonzero offsets, and a
  u64-overflowing header size.
- The existing implementation already satisfied every asserted behaviour; no
  source changes were required. Verification: `ops-core/verify.sh` passes all
  12 test files, exit 0; no `[BLOCKED_BY_CORE]` items.
