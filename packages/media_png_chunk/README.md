# media_png_chunk

Pure Redblue reader for Portable Network Graphics (PNG) chunks. It validates the
8-byte PNG signature, parses the IHDR header, walks every chunk envelope, names
chunk types, and verifies the CRC-32 of each chunk. There are no host FFI shims
and no external dependencies.

Concept id: `media_media_png_chunk`

The behaviour follows the W3C PNG specification and the chunk validation used by
`golang.org/x/image/png` (BSD-3-Clause) and CPython's zlib-backed PNG readers.

Canonical source: `src/media_png_chunk.rbl`. The original
`src/media_png_chunk.rb` and `tests/media_png_chunk_test.rb` are preserved
unchanged for compatibility. Both the package-local and repository-root
`modules/` trees expose the module through `.rbl` and `.rb` symlinks.

## Installation and imports

```redblue
import media_png_chunk to P

set png to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 0, 0, 0, 0, 58, 126, 155, 85]
set header to P.parse_png_header(png)
expect header.width to be 1
expect header.height to be 1
expect header.color_type_name to be "grayscale"
```

Every function accepts either a text value (encoded as UTF-8 bytes) or a list of
byte values from `0` to `255`.

## API

### `is_png_signature(data)`

Returns `yes` when the first eight bytes are the PNG signature
`89 50 4E 47 0D 0A 1A 0A`, otherwise `no`. Short values, wrong types, and
non-byte list entries anywhere in the value return `no` instead of failing.

### `chunk_type(value, offset)`

Returns the four-letter chunk type. It accepts:

- a chunk record with a `type` or `chunk_type` field, as text or a byte list;
- a four-byte type list such as `[73, 72, 68, 82]` or the text `"IHDR"`;
- a complete chunk, whose length field precedes the type;
- a complete PNG file, which skips the signature automatically when no offset
  is supplied.

An explicit `offset` points at the start of a chunk (its length field) and is
validated even when a record supplies the type. A raw four-byte type is only
recognized when the input has exactly four bytes; an accompanying offset is
still checked for a non-negative whole number. Record and raw types are
validated as four ASCII letters with an uppercase reserved bit.

### `decode_png_chunk(data, offset, verify_crc)`

Decodes one chunk envelope and returns a record with:

- `offset`, `start`, `length` (also `data_length` and `size`)
- `type` (also `chunk_type`) and `type_bytes`
- `data` (also `payload`), `data_offset`, `payload_offset`
- `crc` (also `stored_crc` and `crc_stored`)
- `computed_crc` (also `crc_computed`), `crc_ok`, and `crc_verified`
- `crc_offset`, `next`, `end_offset`, and `total_size`
- `critical`, `ancillary`, `private`, `reserved`, and `safe_to_copy` flags

`offset` defaults to `0`. When no offset is supplied and the input begins with
the PNG signature, decoding starts at the first chunk after the signature. A
CRC mismatch is reported through `crc_ok` rather than raising, so callers can
inspect malformed chunks; structural errors (truncation, an oversized length,
a non-letter type, or a lowercase reserved bit) raise a Redblue runtime error.

`verify_crc` defaults to `yes`. Pass `no` as the third argument to skip CRC
computation. In that mode `computed_crc` is `nothing`, `crc_ok` is `no`, and
`crc_verified` is `no`; the stored CRC is still returned.

### `parse_png_header(data, verify_crc)`

Validates the signature and the first IHDR chunk, then returns a record with:

- `signature`, `magic`, `signature_bytes`
- `width`, `height`
- `bit_depth`, `color_type`, `color_type_name`
- `channels`, `bits_per_pixel`
- `compression`, `compression_name`
- `filter`, `filter_name`
- `interlace`, `interlace_name`
- `chunk_length`, `chunk_type`, `crc`, `crc_ok`
- `data_offset`, `header_size`, `offset`, `next`
- `chunk` (the decoded IHDR envelope)

The valid color types are `grayscale` (0), `truecolor` (2), `indexed` (3),
`grayscale_alpha` (4), and `truecolor_alpha` (6). Bit depth and color type pairs
are validated against the specification, as are the compression method (`0`),
filter method (`0`), interlace method (`0` or `1`), and positive dimensions.

`verify_crc` defaults to `yes`. Pass `no` to read the header even when the IHDR
CRC does not match. Passing `no` skips CRC computation: `crc_ok` is `no`,
`computed_crc` is `nothing`, and the header's `chunk.crc_verified` is `no`.

Only the signature, length field, and 33-byte IHDR envelope are read before
the header fields are validated, so an oversized declared IHDR length is
rejected without copying its payload or computing its CRC.

### `read_png_chunks(data, verify_crc)`

Validates the signature and returns every chunk record in file order, stopping
after IEND. The first chunk must be IHDR with a 13-byte payload and valid IHDR
fields (the same checks used by `parse_png_header`), duplicate IHDR chunks are
rejected, and IEND must be empty. Palette rules from the specification are
enforced: PLTE must appear at most once, before the first IDAT, with a byte
length that is a multiple of three between 3 and 768, it must not contain more
entries than `2^bit_depth` for indexed images, and it is forbidden for
grayscale images (color types 0 and 4) while required for indexed images (color
type 3). IDAT chunks must be consecutive once they begin, and the file must
contain at least one non-empty IDAT before IEND. Unknown critical chunks (an
uppercase first type letter not in IHDR/PLTE/IDAT/IEND) are rejected, while
unknown ancillary chunks are preserved in file order. tRNS is validated against
the specification: at most one, before IDAT, forbidden for color types 4 and 6,
exactly 2 bytes for grayscale, exactly 6 bytes for truecolor, and between 1 and
the palette-entry count for indexed images after PLTE. When a PLTE chunk is
present it must precede tRNS, and grayscale/truecolor tRNS samples must fit the
declared bit depth (for example, at most `15` for a 4-bit image). A missing IEND or IDAT, a
truncated chunk, a palette/IDAT/tRNS ordering violation, or a CRC mismatch
raises a Redblue runtime error. Bytes after the first IEND are ignored. Pass `no`
as the second argument to collect chunks without failing on CRC mismatches; this
also skips CRC
computation for every chunk, setting `computed_crc` to `nothing`, `crc_ok` to
`no`, and `crc_verified` to `no`. Chunk decoding is linear in the input size
plus the number of chunks.

### `png_crc32(data)`

Returns the PNG/zlib CRC-32 (ISO 3309, polynomial `0xEDB88320`) of the supplied
bytes as an integer in the range `0` to `4294967295`. This is the same checksum
stored in every chunk trailer.

## Error behavior

Malformed input raises a Redblue runtime error. This includes non-byte list
entries, data shorter than a signature or chunk envelope, a declared chunk
length that runs past the input, a length above the PNG limit of `2^31 - 1`,
non-letter chunk type bytes, a lowercase reserved type bit, invalid IHDR field
combinations, unknown critical chunks, invalid tRNS placement or length, a
missing IEND, missing or empty IDAT data, and CRC mismatches in strict mode.
Tests exercise these paths with `try` / `catch` and check the Runtime failure
kind and message.

## Tests

Run the canonical and preserved package tests from this directory:

```bash
rb test tests/media_png_chunk_test.rbl
rb test tests/media_png_chunk_test.rb
```

The preserved original suite covers signature checks including non-byte
trailing entries, raw and embedded chunk types with validated record fields and
offsets, IHDR parsing, grayscale, truecolor-alpha, truecolor and grayscale-alpha
16-bit images, indexed images, the `2^31 - 1` dimension limit, ancillary chunks,
Adam7 interlacing, CRC-32 reference vectors, deferred and skipped CRC
validation, oversized IHDR rejection, malformed headers, truncated envelopes,
duplicate IHDR and IEND chunks, missing IEND, missing or empty IDAT data,
palette/IDAT ordering rules, the indexed palette entry cap, empty ancillary
chunks, large inputs, many small chunks with an elapsed-time scaling gate, and
nil inputs to every export.

The Slice 2 hardening suite adds unknown critical versus ancillary chunk
handling, every tRNS placement/length rule, all four chunk flag bits, palette
boundaries across indexed bit depths (including 256 entries), zlib CRC-32
reference vectors with UTF-8 text, malformed byte and huge-offset failures, and
a CRC-validated multi-thousand-chunk stress gate.

The additional edge suite covers strict versus deferred CRC across all three
readers, zero-length and over-long tRNS payloads, PLTE eligibility for
truecolor and alpha color types, the `2^31` envelope limit, malformed type
bytes, multiple IDAT chunks with bytes after IEND, every accepted chunk-type
input shape, and the ancillary/private/safe-to-copy flag bits.

The specification suite adds PLTE-before-tRNS ordering for optional palettes
and bit-depth sample-range checks for grayscale and truecolor tRNS chunks.

The Slice 2 edge-matrix suite covers raw four-byte chunk types with an explicit
offset (including invalid offsets), every legal IHDR bit-depth/color-type pair
plus illegal pairs, tRNS sample boundaries for 1/2/4/8/16-bit images and
indexed palette entries, optional PLTE for truecolor and alpha images,
ancillary chunks between IDAT and IEND, and ignored bytes after IEND.

The Slice 2 stress suite exhaustively rejects every illegal IHDR compression,
filter and interlace byte from 1 through 255, keeps empty IDAT segments inside a
consecutive run, rejects all-empty image data, enforces PLTE placement for
optional and required palettes, and validates a 16 KiB CRC-checked IDAT along
with oversized declared lengths.

The Slice 2 boundary suite checks the exact tRNS sample limits for every legal
grayscale bit depth and for 8/16-bit truecolor images, indexed tRNS lengths
against one- and two-entry palettes, the PLTE length boundaries for truecolor
images (empty, non-multiple-of-three, 768-byte maximum and over-long), tRNS
rejection for both alpha color types, deferred parsing of a corrupt IHDR, and
strict-versus-deferred CRC handling of a corrupted ancillary chunk.

The Slice 3 hardening suite locks down argument validation for every reader
(including invalid `verify_crc` values and malformed records), all chunk
envelope alias fields and offsets, deferred CRC mode, chunk-type input shapes
and flag bits, the `2^31 - 1` dimension equality limit, duplicate and ordering
rules, indexed palette and tRNS capacity boundaries, and every strict prefix of
a valid PNG (which must fail) plus trailing-byte and multi-hundred-chunk stress
cases.

The Slice 3 extra suite adds exhaustive header-prefix truncation, non-IHDR
leading chunks, envelope/CRC boundary cases, the empty/non-empty IDAT ordering
matrix, indexed palette capacity at bit depths 2 and 4, the full tRNS compliance
matrix, all eight legal chunk flag combinations, wrong-typed argument rejection
across every export, and CRC-validated 703-chunk, 100-segment IDAT, and 32 KiB
IDAT stress gates.

The Slice 3 ASCII boundary suite covers every ASCII letter in each legal
chunk-type position, rejects every lowercase reserved-bit letter and every
boundary non-letter byte at each position, and checks a CRC-validated chunk
carrying all 256 possible byte values through both the envelope decoder and the
whole-file reader.

The Slice 4 edge suite checks declared chunk lengths at the exact `2^31`
boundary, explicit offsets and out-of-range positions, isolation of bytes after
IEND, the full 256-entry indexed palette/tRNS capacity at 8-bit and 16-entry
capacity at 4-bit, and corrupt IHDR/IDAT CRC handling under default, strict and
deferred modes.

The Slice 3 edge-case suite adds hostile signature/type inputs, every malformed
envelope boundary (including the `2^31` declared-length limit), deferred CRC
failure reporting, indexed palette/tRNS ordering and capacity failures, and a
CRC-validated 266-chunk chain with split IDAT data and all 256 byte values.
