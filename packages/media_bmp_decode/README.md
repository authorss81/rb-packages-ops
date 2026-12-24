# media_bmp_decode

Pure Redblue Windows BMP header parsing and pixel decoding for uncompressed
24-bit and 32-bit images. The reader validates the `BM` signature, declared file
size, DIB header size, plane count, bit depth, compression method, pixel-data
offset, and 4-byte row alignment before returning any pixels. There are no host
FFI shims, native dependencies, or placeholders.

Concept id: `media_media_bmp_decode`

The header layout follows the Microsoft `BITMAPFILEHEADER`,
`BITMAPCOREHEADER`, and `BITMAPINFOHEADER` structures. Validation and decode
behaviour are modelled on `golang.org/x/image/bmp` (BSD-3-Clause) and the Rust
`image` crate BMP decoder (MIT OR Apache-2.0). This is an original pure Redblue
implementation.

## Install and import

```redblue
import media_bmp_decode to B
```

Every function accepts either text, which is read as UTF-8 bytes, or a list of
byte values from `0` to `255`.

## API

### `parse_bmp_header(data)`

Validates the file header, DIB header, and derived pixel extent and returns a
record describing the bitmap. The declared pixel region
(`data_offset + pixel_data_size`) must fit inside both the declared `file_size`
and the supplied bytes, so every returned header is internally consistent and
decodable. Supported DIB headers are the 12-byte core header and the standard
40/52/56/64/108/124-byte Windows info headers. Only `BI_RGB` 24-bit and 32-bit
images are accepted.

### `parse_bmp_metadata(data)`

Metadata-only companion to `parse_bmp_header`. It validates the same header
structure, dimensions, bit depth, compression, and offset bounds and returns the
same record shape, but does not require the declared pixel payload bytes to be
present. Use this when inspecting a header-only prefix; use `parse_bmp_header`
or `decode_bmp` when a consistent, decodable file is required.

The returned record includes:

- `signature`, `magic`
- `file_size`, `reserved1`, `reserved2`
- `data_offset`, `pixel_offset`, `offset`, `header_end`
- `dib_header_size`, `header_size`
- `width`, `height`, `height_raw`, `raw_height`
- `top_down`, `bottom_up`
- `planes`
- `bit_count`, `bits_per_pixel`, `bpp`, `bytes_per_pixel`
- `compression`, `compression_name`, `image_size`
- `row_stride`, `stride`, `pixel_data_size`

```redblue
set header to B.parse_bmp_header(data)
expect header.width to be 2
expect header.height to be 2
expect header.bit_count to be 24
expect header.row_stride to be 8
```

### `row_stride(width, bit_count)`

Returns the byte length of one file row rounded up to a four-byte boundary. The
`bit_count` argument defaults to `24` when omitted and must be `24` or `32`; the
computed byte length is capped by the same dimension safety limit. A header or
image record with `width` and `bit_count`/`bits_per_pixel`/`bpp` fields may be
passed instead.

```redblue
expect B.row_stride(3, 24) to be 12
expect B.row_stride(1, 32) to be 4
expect B.row_stride(5, 24) to be 16
```

### `decode_bmp(data)`

Validates the complete file and decodes it to top-down RGBA. File rows are
bottom-up unless the signed height is negative; 24-bit `BGR` rows become
`R,G,B,255`, and 32-bit `B,G,R,A` rows keep their alpha byte verbatim.
Under `BI_RGB` the format defines no separate alpha mask, so the fourth byte is
preserved exactly as stored, including `0` and `255`; it is never rewritten to
opaque.

The result is a record with:

- `width`, `height`, `top_down`, `bottom_up`
- `bit_count`, `bits_per_pixel`, `bpp`, `compression`, `compression_name`
- `stride`, `row_stride`, `data_offset`, `pixel_offset`
- `file_size`, `dib_header_size`, `channels`, `pixel_count`
- `pixels` / `rgba` / `data` / `pixel_data`: a flat row-major RGBA byte list
- `parse_bmp_metadata` additionally reports payload consistency without
  rejecting header-only prefixes: `pixel_data_end`,
  `declared_payload_bytes`, `pixel_data_fits_file`, `pixel_data_fits_input`,
  `payload_complete`, and `metadata_consistent`
- `pixel_lists` / `rgba_pixels` / `pixels_rgba`: a row-major list of
  `[r, g, b, a]` pixels
- `rows` / `row_bytes`: a list of rows, each a flat RGBA byte list
- `pixel_rows`: a list of rows, each a list of `[r, g, b, a]` pixels
- `header`: the parsed header record

To keep decoding within the VM's execution and memory budget, inputs larger than
`1,000,000` bytes return only the flat RGBA aliases (`pixels`, `rgba`, `data`,
`pixel_data`, `raw`). For those large inputs the row and per-pixel list
representations (`pixel_lists`, `rows`, `pixel_rows`) are empty. Inputs at or
below `1,000,000` bytes populate every representation, so all previously
decodable files keep their exact output shape while full-cap `1000x1000` images
now decode as well.

```redblue
set image to B.decode_bmp(data)
expect image.width to be 2
expect image.height to be 2
expect image.pixels to be [255, 0, 0, 255, 255, 255, 255, 255, 0, 0, 255, 255, 0, 255, 0, 255]
```

### `read_pixel(image, x, y)`

Reads one pixel from a decoded image record and returns a record with `r`, `g`,
`b`, `a`, `red`, `green`, `blue`, `alpha`, `values`, `rgba`, `x`, and `y`.

```redblue
set pixel to B.read_pixel(image, 0, 0)
expect pixel.r to be 255
expect pixel.a to be 255
expect pixel.values to be [255, 0, 0, 255]
```

When reading from a record, an explicit `bit_count` argument must be `24` or
`32`; if the record declares `bit_count` / `bits_per_pixel` / `bpp`, those
aliases are validated and must agree with each other and with the explicit bit
depth.

Decoded records carry an unforgeable process-local token and take an O(1) read
fast path. For token records of at most 1024 pixels every alias byte is checked
on each call; above 1024 pixels `read_pixel` validates the addressed pixel
across every alias (both its byte type and value) so repeated reads remain
O(1). Full-buffer alias validation always runs in `to_rgba` and in the fallback
validation path for forged or non-token marked records.

For convenience, `read_pixel(raw_bmp_data, x, y)` decodes the supplied BMP first.
`read_pixel(data, offset)` reads one pixel at an absolute byte offset using the
bit depth from the header. The offset must point at the start of a real pixel
inside the pixel-data region; header bytes and row padding are rejected.
`read_pixel(data, offset, y, bit_count)` reads a 24-bit or 32-bit pixel at an
explicit offset using the explicit bit depth.

```redblue
set first_file_pixel to B.read_pixel(data, 54)
expect first_file_pixel.b to be 255
set lower_level to B.read_pixel(data, 54, 0, 24)
expect lower_level.source_offset to be 54
```

### `to_rgba(...)`

Converts BGR data to RGBA. It accepts:

- a decoded image record, returning its flat RGBA byte list; the record must
  contain `width` and `height`, and its flat buffer must contain exactly
  `width * height * 4` channels (or exactly `width * height` nested pixels;
  `pixels` is nested when its first element is a list/record and flat when its
  elements are byte numbers, independent of image dimensions);
- raw BMP text or bytes, returning the decoded flat RGBA byte list;
- a `[b, g, r]` or `[b, g, r, a]` list, returning `[r, g, b, a]`;
- a longer flat BGR or BGRA buffer, returning a flat RGBA byte list;
- a list of `[r, g, b]` or `[r, g, b, a]` pixels (the same RGBA channel
  order used by image `pixels` and nested views), returning a list of RGBA
  pixels;
- a record with `b`, `g`, and `r` (and optional `a`/`alpha`) fields, returning
  an RGBA pixel record;
- numeric `blue, green, red` and optional `alpha` arguments, returning
  `[r, g, b, a]`.

A longer flat buffer is interpreted as BGR when its length is a multiple of 3
only, and as BGRA when its length is a multiple of 4 only. A length that is a
multiple of both (for example 12 bytes) is ambiguous, so pass an explicit
channel count or hint as the second argument: `3`, `4`, `"bgr"`, or `"bgra"`.
This avoids silently choosing the wrong channel order for buffers whose length
happens to be a multiple of four. Any list or text beginning with the `BM`
signature is always validated and decoded as BMP data; malformed `BM` inputs
raise a typed error instead of falling back to raw `BGR`/`BGRA` conversion.
Raw BGR/BGRA buffers that happen to begin with `66, 77` must pass an explicit
flat hint as the second argument. Every channel value, including alpha, must be
a finite whole number from `0` to `255`. Image records passed to `read_pixel`
or `to_rgba` are validated eagerly, including every pixel/channel, both
`a`/`alpha` aliases, and both `r`/`red`, `g`/`green`, `b`/`blue` aliases (any
disagreement is rejected), before any pixel is returned. BMP byte lists are
byte-exact for all 0-255 values including non-UTF-8 pixel bytes; text input is
UTF-8 and must round-trip, so non-text bytes must be passed as a byte list.

```redblue
expect B.to_rgba([255, 0, 0]) to be [0, 0, 255, 255]
expect B.to_rgba(255, 0, 0, 64) to be [0, 0, 255, 64]
expect B.to_rgba([1, 2, 3, 4, 5, 6]) to be [3, 2, 1, 255, 6, 5, 4, 255]
expect B.to_rgba([1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12], "bgr") to be [3, 2, 1, 255, 6, 5, 4, 255, 9, 8, 7, 255, 12, 11, 10, 255]
expect B.to_rgba(image) to be image.pixels
```

### `is_bmp_signature(value)`

Returns `yes` when the first two bytes are `BM` (`66, 77`), otherwise `no`.
Short values, wrong types, and non-byte list entries return `no` without
raising.

## Error behaviour

Malformed input raises a catchable Redblue runtime error prefixed with
`media_bmp_decode:`. Large inputs and buffers are validated in bounded chunks so
that documented-size images (up to the `1,000,000`-pixel cap) are not rejected by
the VM's per-loop iteration limit. This includes a bad or missing signature, a truncated file
or DIB header, an unsupported DIB size, a non-positive or zero dimension, a
dimension or pixel count above the documented safety cap (`1,000,000`), a plane
count other than one, an unsupported bit depth or compression method, an
overlapping or misaligned pixel offset, a declared file size that is too small
or larger than the supplied bytes, an image size field that claims more bytes
than are present in the declared pixel-data region, an unsupported `row_stride`
bit depth or an excessive stride, a malformed `to_rgba`/`read_pixel` channel or
image record, and truncated pixel data. Errors are raised before any partial
image is returned.

For 24-bit and 32-bit `BI_RGB` direct-color images, `colors_used`/`palette_size`
is exposed for metadata callers but ignored for decoding: real writers
sometimes leave stray non-zero palette counts, and these cannot affect direct
color pixels. Any gap between the DIB header end and the pixel-data offset is
likewise treated as skipped bytes, not as a palette to decode. Zero
`biSizeImage` means unspecified; a non-zero `biSizeImage` is accepted when it
does not exceed the declared payload bytes (`file_size - data_offset`),
including values below the unpadded or stride-padded pixel extent. Only
declarations larger than the declared payload are rejected. These rules apply
identically to `parse_bmp_metadata`, `parse_bmp_header`, and `decode_bmp`.

## Tests

The single implementation lives in `src/media_bmp_decode.rbl` and is loaded
through the package-local `modules/media_bmp_decode.rbl` symlink. The stale
`.rb` duplicate has been removed so every import path resolves the same code.

```bash
rb test tests/media_bmp_decode_test.rbl
rb test tests/media_bmp_decode_test.rb
rb test tests/media_bmp_decode_hardening_test.rb
rb test tests/media_bmp_decode_edge_cases_test.rbl
rb test tests/media_bmp_decode_slice2_adversarial_test.rbl
rb test tests/media_bmp_decode_resume_completion_test.rbl
rb test tests/media_bmp_decode_review_slice7_alias_consistency_test.rbl
```

The companion hardening suite covers every row width from 1 through 64, large
strides, non-zero row padding, a top-down 32-bit image with an `image_size` of
zero, extended 52/56/64/108/124-byte DIB headers, a gap between the header and
pixel data, tolerated trailing bytes after the declared file size, malformed
plane/depth/compression/palette/offset/file-size combinations, every truncated
prefix of a padded image, unsupported stride bit depths and excessive stride
products, fractional/out-of-range/non-finite pixel channels on every conversion
path, crafted image records passed to `read_pixel`, mismatched image-record
buffer dimensions, small-field `BM`-prefixed buffers that must still convert as
raw BGR, a real full-cap `1000x1000` image whose input exceeds one million
bytes, validation/conversion buffers larger than one million bytes, and BMP-like
malformed buffers that must not be reinterpreted as raw BGR/BGRA pixels.

The main suite covers row-stride alignment for many widths and its dimension bound,
header parsing and rejection paths, truncated file sizes, the dimension and
pixel caps, 24-bit bottom-up BGR ordering with padding, top-down negative
heights, 32-bit BGRA alpha preservation, core headers, text input, truncated and
inconsistent files, image-size fields that are smaller than or larger than the
padded pixel payload, decoded/raw/offset pixel reads including rows 24 and 32,
nested pixel reads and malformed nested pixels, flat BGR/BGRA conversion with
explicit ambiguous-buffer handling, BMP-versus-BGR disambiguation, and signature
checks.
