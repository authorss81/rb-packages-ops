# media_vorbis_comment

Pure Redblue parser and serializer for Vorbis comment blocks.

A Vorbis comment block stores a vendor string and an ordered list of user
comments. Each field is preceded by its byte length as a little-endian unsigned
32-bit integer:

```text
vendor_length(4 LE) | vendor bytes
comment_count(4 LE) | comment_length(4 LE) | comment bytes ... (repeated)
```

Every declared length is checked against the bytes that actually remain before
it is read. Vendor strings and comments must be valid UTF-8 and must not contain
a NUL byte. Comment order is preserved. The parser reports structured failures
instead of raising, and the serializer rejects fields that cannot be represented
by a 32-bit length.

Concept id: `media_media_vorbis_comment`

The wire format follows the Xiph.Org Vorbis I specification
(BSD-3-Clause libvorbis behavior). There are no FFI shims, native extensions,
or external dependencies.

## Installation and imports

```redblue
import media_vorbis_comment to V
```

Every function accepts either text (encoded as UTF-8 bytes) or a list of byte
values from `0` to `255`. Buffers are limited to 8,192 bytes before any
conversion, UTF-8 scan, slice, or parse loop runs.

## API

### `parse_vorbis_comment(value, offset, strict_framing)`

Parses a comment block and returns a record. `offset` defaults to `0`.
`strict_framing` defaults to `yes`, which requires exactly one `0x01` framing
byte after the comment list and consumes it. Pass `strict_framing: no` only for
legacy unframed blocks; framing bytes that are present must still be a single
`0x01`. A successful record contains `ok: yes`, `vendor`, `vendor_string`,
`vendor_bytes`, `vendor_length`, `comments`, `user_comments`, `comment_count`,
`count`, `comment_records`, `offset`, `next`, `end_offset`, `size`, `consumed`,
`total_size`, `comments_end`, `trailing`, `trailing_length`, `framing_offset`,
`framing_ok`, `framing_present`, and supporting offset fields. `next`,
`end_offset`, `size`, `consumed`, and `total_size` include the verified framing
byte when one is consumed.

Every malformed block returns `ok: no` with `error_code`, `code`, `error`,
`reason`, `message`, and stage-specific details such as `stage`, `offset`,
`available`, `needed`, `vendor_length`, `comment_count`, `comment_index`, and
`utf8_error_code`. It never reads past the supplied buffer.

Error codes include `too_large`, `invalid_framing`, `missing_framing`,
`truncated_vendor_length`, `vendor_length_exceeds_buffer`,
`truncated_comment_count`, `comment_count_overflow`,
`truncated_comment_length`, `comment_length_exceeds_buffer`,
`invalid_vendor_utf8`, `invalid_comment_utf8`, `vendor_nul`, `comment_nul`,
`block_too_large`, `bad_offset`, and `bad_type`.

```redblue
set block to V.serialize_vorbis_comment("Xiph.Org libVorbis", ["TITLE=Hello"], yes)
set parsed to V.parse_vorbis_comment(block)
expect parsed.ok to be yes
expect parsed.vendor to be "Xiph.Org libVorbis"
expect parsed.comments to be ["TITLE=Hello"]
```

`try_parse_vorbis_comment` returns the same structured records as
`parse_vorbis_comment` without masking internal failures as input corruption.

### `read_little_u32(value, offset)`

Reads one little-endian unsigned 32-bit integer. `offset` defaults to `0`.
Invalid input raises a catchable `media_vorbis_comment:` error.
`try_read_little_u32` returns a structured record instead.

```redblue
expect V.read_little_u32([1, 0, 0, 0]) to be 1
expect V.read_little_u32([0, 0, 0, 1]) to be 16777216
expect V.read_little_u32([9, 9, 44, 1, 0, 0], 2) to be 300
```

### `validate_utf8(value)`

Returns `yes` when the bytes are valid UTF-8 for a Vorbis field, and `no`
otherwise. It rejects invalid lead and continuation bytes, truncated sequences,
overlong encodings, UTF-16 surrogates, code points above U+10FFFF, and NUL
bytes. `try_validate_utf8` returns a structured record with the decoded `text`,
`codepoints`, `length`, and `byte_length`. `decode_utf8` returns the decoded
text and raises on invalid input; `try_decode_utf8` returns the same structured
error record instead of raising.

```redblue
expect V.validate_utf8("Héllo") to be yes
expect V.validate_utf8([128]) to be no
expect V.decode_utf8([72, 195, 169, 108, 108, 111]) to be "Héllo"
```

### `vendor_string(value, offset, strict_framing)` and `user_comments(value, offset, strict_framing)`

Read the vendor string or ordered comment list from a raw block, a parsed
record, or a record containing `vendor` / `comments` fields. Invalid input
raises a catchable error. `try_vendor_string`, `try_user_comments`, and
`try_comment_count` return structured error records with exact `error_code`
and `error` messages instead of raising. Record helpers validate `ok`,
`error_code`, `code`, `error`, `message`, and `reason` field types and
cross-check `comment_count` against the listed comments. Raw-block helpers
accept the same optional `strict_framing` argument as `parse_vorbis_comment`
and default to strict framing. Record helpers reject comment values that are
not lists and reject records whose serialized block would exceed 8,192 bytes
before validating individual payloads.

```redblue
expect V.vendor_string(block) to be "Xiph.Org libVorbis"
expect V.user_comments(block) to be ["TITLE=Hello"]
```

### `serialize_vorbis_comment(vendor, comments, framing)` and `build_vorbis_comment`

Serialize a vendor string and an ordered list of comments into the wire layout.
The first argument may also be a record with `vendor` and `comments` fields, so
a parsed block can be round-tripped directly. `comments` must always be a
list of text or byte-list fields; a bare text value is rejected consistently by
both direct and record-based APIs. The optional third argument `framing: yes`
appends the Vorbis `0x01` framing byte and counts it toward the 8192-byte block
cap; the default is `no`. Early aggregate byte accounting rejects oversized
comment lists with `block_too_large` before scanning every field. Invalid UTF-8,
NUL bytes, bad types, too many comments, and fields that exceed the 32-bit
length limit raise a catchable error with distinct codes such as `vendor_nul`,
`comment_nul`, `invalid_vendor_utf8`, and `invalid_comment_utf8`.
`try_serialize_vorbis_comment` returns structured errors with exact
`error_code`, `error`, and `utf8_error_code` fields.

```redblue
set empty to V.serialize_vorbis_comment("vendor", [])
set parsed to V.parse_vorbis_comment(empty, 0, no)
expect parsed.comment_count to be 0
expect parsed.comments to be []

set copy to V.serialize_vorbis_comment(parsed)
expect copy to be empty
```

### `comment_count(value)`

Returns the comment count from a parsed record, a record with a `comments` list,
or a raw block.

## Edge behavior

- Zero-comment blocks parse with an empty comment list and round-trip exactly.
- Zero-length vendor strings and zero-length comments are preserved.
- Truncated vendor length, comment count, and comment length prefixes return
  structured errors.
- Declared lengths larger than the remaining buffer are rejected before any
  slice or allocation is made.
- Comment counts that cannot fit in the remaining buffer, or that exceed the
  supported limit of 1,024, are rejected before the parse loop starts.
- Strict framing is the default. A missing framing byte returns
  `missing_framing`, and the framing section must be exactly one `0x01` byte
  with zero trailing bytes; other values or extra trailing bytes return
  `invalid_framing`. Pass `strict_framing: no` as the third argument to accept
  an omitted framing byte while still rejecting malformed or extra trailing
  framing bytes.
- Record helpers reject malformed `ok` / error field types and reject records
  whose `comment_count` disagrees with their comment list.
- Invalid UTF-8 returns an error and never produces replacement characters.
- NUL-containing vendor strings and comments are rejected.
- The validated framing byte is exposed through `trailing`,
  `trailing_length`, `framing_offset`, `framing_ok`, and `framing_present`, and
  is consumed by the parser state so `next`, `end_offset`, `size`, `consumed`,
  and `total_size` include it. `comments_end` remains the offset immediately
  after the last comment.

## Testing

```bash
cd packages/media_vorbis_comment
rb test tests/media_vorbis_comment_test.rbl
```

The test suite covers nominal round-trips, manual wire-layout vectors, every
UTF-8 width, malformed and overlong encodings, NUL rejection, truncated
prefixes, buffer-overrun lengths, allocation-overflow comment counts, offsets,
trailing framing byte validation (0, 1, 2, missing, and strict extra-byte
rejection), framing emission and size-cap boundaries, record type validation,
`comment_count` cross-checks, user-comment caps, exact structured serializer
errors, and helper error paths.

## Attribution

The layout follows the Xiph.Org Vorbis I specification and libvorbis
(BSD-3-Clause). Validation and serialization semantics were cross-checked
against lewton (Apache-2.0 OR MIT) and Mutagen (GPL-2.0, format reference only).
This package is an original pure Redblue implementation with no upstream source
code, FFI, or native shims.
