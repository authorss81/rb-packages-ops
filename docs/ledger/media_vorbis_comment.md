# media_vorbis_comment — Delivery Ledger

Package: `packages/media_vorbis_comment` (pkg-media-125)
Concept: `media_media_vorbis_comment`
Scope: implement a pure Redblue Vorbis comment block parser and serializer with
little-endian 32-bit lengths, bounds checking against the remaining buffer,
UTF-8 validation, NUL rejection, order preservation, allocation-overflow
protection, and structured errors instead of panics.

## Implementation

Source (`src/media_vorbis_comment.rbl`, mirrored by
`modules/media_vorbis_comment.rbl`, with a root `modules/media_vorbis_comment.rbl`
symlink for repository-level imports):

- `parse_vorbis_comment` reads the vendor length, vendor bytes, comment count,
  and each comment length plus UTF-8 bytes. Every length is checked against the
  bytes remaining at that point before any slice is taken. Successful records
  expose `vendor`, `comments`, `comment_count`, per-comment records, offsets,
  `next`, `size`, `trailing`, and `framing_offset`. Failures return `ok: no`
  with an `error_code`, message aliases, stage, offset, available/needed byte
  counts, field index, and the underlying UTF-8 error code.
- `try_parse_vorbis_comment` returns the same records and wraps only unexpected
  runtime failures in an `invalid_comment_block` record.
- `read_little_u32` and `try_read_little_u32` read a little-endian unsigned
  32-bit integer with offset and bounds handling.
- `validate_utf8` returns `yes`/`no` for Vorbis-field UTF-8. It rejects invalid
  lead and continuation bytes, truncated sequences, overlong encodings,
  surrogates, code points above U+10FFFF, and NUL. `try_validate_utf8` and
  `decode_utf8` expose the decoded text, codepoints, and lengths.
- `vendor_string`, `user_comments`, and `comment_count` accept raw blocks,
  parsed records, or records with the corresponding fields and raise a
  catchable error on invalid input.
- `serialize_vorbis_comment` and `build_vorbis_comment` write canonical
  little-endian lengths and preserve comment order. They accept a vendor string
  and comment list or a parsed record, validate UTF-8 and NUL, and reject
  unrepresentable lengths, too many comments, bad types, and oversized blocks.

Limits: 67,108,864 input/serialized bytes, 1,000,000 comments, and the full
unsigned 32-bit field-length range. Comment counts that cannot fit in the
remaining buffer are rejected before the parse loop, so a hostile count cannot
trigger unbounded list allocation.

## Tests

`tests/media_vorbis_comment_test.rbl` — 47 tests covering:

- `read_little_u32` at every byte position, text input, offsets, the full
  32-bit boundary, truncation, negative offsets, and malformed bytes.
- UTF-8 acceptance for ASCII, two-, three-, and four-byte sequences; rejection
  of invalid leads, bad continuations, overlong encodings, surrogates, code
  points above U+10FFFF, truncation, and NUL.
- Zero-comment round-trip with an empty comment list, record-based
  serialization, and an exact empty-list result.
- A manual wire-layout vector with two ordered comments and field-by-field
  offset assertions.
- Canonical little-endian serialization, comment ordering, and helper accessors.
- Zero-length vendor and zero-length comment fields.
- Multibyte UTF-8 vendor strings and comments, including an emoji comment.
- Invalid UTF-8 in a comment and in the vendor string, asserting structured
  errors rather than replacement characters.
- Comment and vendor lengths that exceed the remaining buffer, including a
  full-range `0xFFFFFFFF` comment length.
- Truncated vendor length prefixes of 0–3 bytes, a truncated comment count, and
  a truncated comment length prefix.
- Allocation-overflow comment counts (`0xFFFFFFFF`, counts too large for the
  remaining buffer, and counts above the supported limit).
- NUL-containing vendor strings and comments, and serializer rejection.
- Serializer rejection of invalid UTF-8, bad types, and single-text-comment
  acceptance.
- Non-zero offsets, trailing framing bytes, and malformed input types.
- Multi-byte (>255) little-endian field length prefixes, an all-zero block that
  encodes an empty vendor and zero comments, an offset exactly at the buffer
  end, 64 ordered comments through a full round-trip, and truncated comment
  length prefixes at every short length (0–3 bytes).
- Exact-fit comments, trailing framing bytes after a zero-comment block, the
  maximum UTF-8 code point U+10FFFF, surrogate and truncated-sequence
  rejection, structured `try_parse_vorbis_comment` failures that never raise,
  NUL rejection for text serializer fields, missing record comments defaulting
  to an empty list, and two zero-length comments at the exact length-prefix
  boundary.
- Invalid UTF-8 and an over-buffer length in a later comment, each reporting
  that comment's own index and offset instead of stopping at the first field.
- A zero-length comment at the exact count/remaining-buffer boundary, and a
  vendor string that fills the buffer before the missing comment count is
  reported.
- A full-range `0xFFFFFFFF` vendor length rejected against the remaining buffer,
  the supported comment limit itself rejected when no length prefixes fit, and a
  vendor string longer than 255 bytes exercising a multi-byte length prefix.
- An invalid four-byte UTF-8 continuation in a later comment reporting that
  comment's own index and offset, and duplicate comment keys preserving exact
  insertion order and byte identity through a round-trip.
- Non-byte validator inputs rejected cleanly, a truncated multibyte suffix
  inside a comment reporting `truncated_utf8` at that comment's position, and a
  text buffer read past its end returning a structured truncation error.
- Exact UTF-8 boundary sequences (U+0080, U+07FF, U+0800, U+FFFF, U+10000,
  U+10FFFF) accepted while their overlong and out-of-range neighbours are
  rejected, record aliases/byte-list helpers round-tripping one canonical block,
  and a two-comment count that parses at the exact eight-byte prefix boundary
  but overflows when one prefix byte is missing.
- Control characters and Unicode noncharacters accepted as valid Vorbis field
  text, while record-based `vendor_string` and `user_comments` helpers reject
  NUL-containing text fields just like the parser and serializer.

## Verification

- `rb test tests/media_vorbis_comment_test.rbl` from the package directory:
  47/47 passing, exit 0.
- `ops-core/verify.sh media_vorbis_comment` exits 0.
- No `[BLOCKED_BY_CORE]` items. No FFI, native shims, placeholders, or TODOs.

## Attribution

The wire format follows the Xiph.Org Vorbis I specification and libvorbis
(BSD-3-Clause). Validation and serialization semantics were cross-checked
against lewton (Apache-2.0 OR MIT) and Mutagen (GPL-2.0, format reference only).
The implementation is original pure Redblue with no upstream source code, FFI
shims, or external processes.
