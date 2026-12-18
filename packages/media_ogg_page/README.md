# media_ogg_page

Pure Redblue codec for Ogg transport-stream pages. It parses and serializes the
`OggS` capture pattern, version 0 headers, header-type flags, granule position,
stream serial number, page sequence number, the lacing segment table, and the
body sized by that table. It also verifies the Ogg CRC-32 over the complete page
with the checksum field zeroed. There are no host FFI shims and no external
dependencies.

Concept id: `media_media_ogg_page`

Canonical source: `src/media_ogg_page.rbl`. The original
`src/media_ogg_page.rb` is preserved unchanged for compatibility, and both the
package-local and repository-root `modules/` trees expose the module through
`.rbl` and `.rb` symlinks.

The wire format follows RFC 3533 and the Xiph.Org libogg reference
implementation (BSD-3-Clause).

## Installation and imports

```redblue
import media_ogg_page to P

set page to P.build_page({body: [1, 2, 3], segments: [3], serial: 12345, sequence: 7})
set header to P.parse_page_header(page)
expect header.ok to be yes
expect header.body_length to be 3
expect header.crc_ok to be yes
```

Every function accepts either a text value (encoded as UTF-8 bytes) or a list of
byte values from `0` to `255`. Parsing and building accept at most `262,144`
bytes. Larger inputs are rejected before their bytes are parsed or hashed; the
parser returns a structured `too_large` record and builder functions raise a
catchable `media_ogg_page:` error.

The CRC helpers are deliberately tighter because interpreted CRC hashing is
linear and relatively expensive. `compute_crc32` and `validate_crc` accept at
most `65,307` bytes (one maximum-size Ogg page); larger input makes
`validate_crc` return `no` and makes `compute_crc32` raise a
`media_ogg_page:` error. Use `validate_crc_chunks` to validate a larger stream
as a list of page-aligned buffers, each within that per-call cap.

## Page layout

| Offset | Size | Field |
|---|---|---|
| 0 | 4 | `OggS` capture pattern |
| 4 | 1 | stream structure version (0) |
| 5 | 1 | header type: bit 0 continued, bit 1 BOS, bit 2 EOS |
| 6 | 8 | absolute granule position, little endian |
| 14 | 4 | stream serial number, little endian |
| 18 | 4 | page sequence number, little endian |
| 22 | 4 | Ogg CRC-32, little endian |
| 26 | 1 | number of lacing values (0 to 255) |
| 27 | N | lacing segment table |
| 27+N | sum(lacing) | body |

The checksum is CRC-32 with polynomial `0x04C11DB7`, initial value `0`, no input
or output reflection, and no final XOR. It is computed over the full page after
the four checksum bytes are replaced with zero.

## API

### `parse_page_header(data, verify_crc)`

Parses one page from the start of `data` and returns a record. By default the
CRC is verified; pass `no` to inspect a page with a damaged checksum.

On success the record contains `ok: yes` and fields including:

- `version`, `header_type`, `header_flags`, `continued`, `bos`, `eos`
- `granule_position`, `serial`, `sequence`
- `granule_position_unsigned` (also `granule_unsigned` and
  `granulepos_unsigned`) for the raw two's-complement bit pattern
- `checksum`, `crc`, `computed_crc`, `crc_ok`, `crc_verified`
- `segment_count`, `segments` (also `lacing` and `segment_table`)
- `body_length`, `body` (also `data` and `payload`)
- `header_size`, `body_offset`, `next`, `page_size`, `total_size`
- `has_continuation`, `continuation_count`, `continued_segments`,
  `packet_count`, `ends_packet`

On failure it returns a structured error instead of raising:

```redblue
set bad to P.parse_page_header([88, 103, 103, 83])
expect bad.ok to be no
expect bad.error_code to be "bad_capture"
```

Error codes are `bad_type`, `too_large`, `truncated_header`, `bad_capture`,
`bad_version`, `bad_header_type`, `truncated_segment_table`, `truncated_body`,
and `bad_checksum`.

The granule position is decoded as a signed 64-bit two's-complement value, so a
continuation page with the conventional `-1` ("no packet finishes on this page")
is returned as `-1`. Values outside the exact JavaScript-safe integer range are
returned as `decimal` values. The raw unsigned bit pattern remains available in
`granule_position_unsigned`.

When `verify_crc` is `no`, the CRC is not computed: `computed_crc` is `0`,
`crc_ok` is `no`, and `crc_verified` is `no`.

### `parse_page(data, offset, verify_crc)`

Parses a page that begins at `offset` in a larger buffer. The returned `offset`,
`next`, and `remaining_size` fields make it easy to walk a concatenated stream.
`offset`, `next`, `end_offset`, and `body_offset` are absolute indexes into the
supplied buffer; `header_size` and `page_size` are page-relative lengths.

### `compute_crc32(data, zero_checksum)`

Computes the Ogg CRC-32 over at most `65,307` bytes. When `data` starts with
`OggS`, is at least 26 bytes long, and `zero_checksum` is omitted, the four bytes
at offset 22 are automatically zeroed before hashing, so `compute_crc32(page)`
reproduces the stored page checksum. Pass `yes` or `no` to force the behaviour.
Larger inputs raise a catchable `media_ogg_page:` error instead of spending an
unbounded amount of time hashing.

The catalogue check value for the ASCII input `123456789` is `2309065087`
(`0x89A1897F`).

### `validate_crc(page)`

Returns `yes` only when every complete page in the input has a valid version `0`
header, no reserved header-type bits, and a little-endian checksum at offset 22
matching the Ogg CRC-32 computed over that page with the checksum field zeroed.
Concatenated pages are all validated, and trailing bytes that do not form a
complete valid page make the function return `no`. Malformed, structurally
invalid, too-short, or over-cap input returns `no` without raising. The input is
capped at `65,307` bytes (one maximum-size page) per call.

### `validate_crc_chunks(chunks)`

Validates a non-empty list of page-aligned byte buffers by applying
`validate_crc` to each one and returning `yes` only when every chunk passes.
This keeps each individual CRC computation within the one-page budget while
allowing streams to be checked in caller-controlled slices. To bound total work,
a list may contain at most `65,536` chunks and at most `16,777,216` bytes in
total; an empty list or a list over either limit returns `no`. A non-list
argument raises a catchable `media_ogg_page:` error.

### `lacing_segments(segment_table, from_page)`

Analyses a list of lacing values and returns `count`, `body_length`,
`has_continuation`, `cont_count`, `continued_segments`, `packet_count`,
`ends_packet`, and `last`. A lacing value of `255` marks a packet that continues
into the next segment; any value below `255` ends the current packet. Tables
larger than 255 entries are rejected. By convention an empty lacing table reports
`ends_packet: yes` because it leaves no packet open, even though it contains no
packet itself.

When the optional `from_page` argument is omitted, an input that is a complete,
CRC-valid Ogg page is recognised as a page and analysed from its segment table,
with `from_page: yes` added to the result. A list whose first four values happen
to be `OggS` is not treated as a page unless its whole byte sequence is also a
valid page. Pass `from_page: no` to force table interpretation, or
`from_page: yes` (or call `page_lacing(page)`) to require a complete valid page;
an invalid page raises a catchable `media_ogg_page:` error.

### `build_page(options)`

Serializes a page and returns a list of bytes with the checksum filled in. The
options record accepts:

- `body` (also `data` or `payload`)
- `segments` (also `lacing` or `segment_table`); when omitted they are derived
  from the body in 255-byte chunks with a terminating zero lacing when a lacing
  slot remains. A 65,025-byte body therefore derives 255 continuation lacing
  values and leaves the packet open rather than adding an impossible 256th value.
- `header_type` (`0` to `7`), or the booleans `continued`, `bos`, and `eos`
- `granule_position` (signed `-1` through `2^63-1`, or an unsigned
  `0` through `2^64-1` bit pattern), `serial`, and `sequence`. A bare Redblue
  number outside the exact integer range `-2^53+1` through `2^53-1` is rejected;
  pass a `decimal` or decimal text value for larger positions.
- `version` (default `0`) and `end_packet` (default `yes`). Nonzero `version`
  values are emitted only as a fixture-building escape hatch; the parser rejects
  them with `bad_version`. `end_packet: no` asks for a page whose final lacing
  value is `255`, so it is only representable when the body length is a positive
  multiple of `255` (for example `255` or `510` bytes). An empty body or any
  other length raises a catchable `media_ogg_page:` error instead of silently
  emitting a page that ends the packet. When `segments` is supplied directly,
  the caller controls the lacing table and `end_packet` is not consulted.

Options explicitly set to `nothing` are treated as absent, so the next alias or
the default value applies.

Lacing tables with more than 255 entries, lacing sums that disagree with the
body length, reserved header-type bits, unsafe bare-number granule positions,
and out-of-range field values raise a catchable `media_ogg_page:` `Runtime`
error.
