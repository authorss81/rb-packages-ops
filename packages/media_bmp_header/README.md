# media_bmp_header

Pure Redblue parser for the Windows BMP file header and DIB header. It reads
`BITMAPFILEHEADER`, `BITMAPCOREHEADER` (12-byte OS/2 form) and
`BITMAPINFOHEADER` (40-byte and larger forms) directly from text or byte lists.
There are no host FFI shims and no external dependencies.

Concept id: `media_media_bmp_header`

The layout follows the Microsoft Windows BMP format and the parsing behavior of
`golang.org/x/image/bmp` (BSD-3-Clause).

## Installation and imports

```redblue
import media_bmp_header to B

set data to [66, 77, 70, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0, 40, 0, 0, 0, 2, 0, 0, 0, 2, 0, 0, 0, 1, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 19, 11, 0, 0, 19, 11, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
set header to B.parse_bmp_header(data)
expect header.width to be 2
expect header.height to be 2
```

Every function accepts either a text value (converted as UTF-8 bytes) or a list
of byte values from `0` to `255`.

## API

### `is_bmp_signature(data)`

Returns `yes` when the first two bytes are `0x42 0x4D` (`BM`), otherwise `no`.
Short values, wrong types, and non-byte list entries return `no` instead of
failing.

```redblue
expect B.is_bmp_signature("BM") to be yes
expect B.is_bmp_signature([66, 77, 0]) to be yes
expect B.is_bmp_signature([66, 77]) to be yes
expect B.is_bmp_signature("BA") to be no
expect B.is_bmp_signature([66]) to be no
```

### `bmp_pixel_offset(data)`

Returns `bfOffBits`, the byte offset from the start of the file to the pixel
array. It performs the same full structural validation as `parse_bmp_header`
(DIB header, palette/masks, offsets, file size, dimensions, and pixel payload)
before returning the offset.

```redblue
expect B.bmp_pixel_offset(data) to be 54
```

### `bmp_dimensions(data)`

Returns a `{width, height}` record. A negative `BITMAPINFOHEADER` height marks a
top-down bitmap; the returned height is always positive. Use
`parse_bmp_header(data).top_down` to detect the stored orientation.

```redblue
set size to B.bmp_dimensions(data)
expect size.width to be 2
expect size.height to be 2
```

### `parse_bmp_header(data)`

Parses the file header and the supported DIB header into a record. Fields
include:

- `signature`, `magic`, `file_size`, `reserved1`, `reserved2`
- `data_offset` (also `pixel_offset` and `offset`)
- `dib_header_size` (also `header_size`)
- `width`, `height`, `height_raw`, `top_down`
- `planes`, `bit_count` (also `bits_per_pixel` and `bpp`)
- `compression`, `compression_name`
- `image_size`, `x_pixels_per_meter`, `y_pixels_per_meter`
- `colors_used` (also `palette_size`) and `colors_important`

INFOHEADER compression values are named `BI_RGB`, `BI_RLE8`, `BI_RLE4`,
`BI_BITFIELDS`, `BI_JPEG`, `BI_PNG`, `BI_ALPHABITFIELDS`, `BI_CMYK`,
`BI_CMYKRLE8`, or `BI_CMYKRLE4`. Unknown compression values fail closed;
`BI_UNKNOWN` is retained only as a defensive fallback for the internal naming
helper.

```redblue
set header to B.parse_bmp_header(data)
expect header.bit_count to be 24
expect header.compression_name to be "BI_RGB"
expect header.top_down to be no
```

## Error behavior

Malformed input raises a Redblue runtime error. This includes non-byte list
entries (including `nothing`, booleans, NaN/infinite values, and sparse list
entries), data shorter than the required header, a missing `BM` signature, an
unsupported DIB header size (between 13 and 39 bytes), a truncated DIB header,
and non-positive or overflowing dimensions (including `INT32_MIN` stored
height).

`parse_bmp_header` requires the supplied buffer to contain exactly the complete
file size declared in the file header (`file_size` must match the supplied byte
length), so trailing bytes and truncated buffers are rejected. Reserved file
header fields must be zero. Supported DIB sizes are the 12-byte core header and
the 40, 52, 56, 108, and 124-byte INFOHEADER variants. It also validates that
`planes` is `1`, that the bit depth and compression combination is allowlisted,
that `colors_important <= colors_used`, and that `data_offset` does not overlap
the file header, DIB header, bitfield masks, or required color table (using the
declared `colors_used` count or the bit-depth default palette).

Dimensions are bounded, uncompressed/bitfield payloads must contain the full
stride-by-height buffer, `image_size` must be consistent when non-zero, and
header-only files that claim pixels are rejected. `BI_BITFIELDS` and
`BI_ALPHABITFIELDS` require non-zero, non-overlapping masks that fit the bit
depth, including external masks for 40-byte headers. `BI_JPEG` and `BI_PNG`
require a positive bounded `image_size`. Validation failures raise catchable
runtime errors carrying the `media_bmp_header:` prefix even if host assertion
checks are relaxed.

The package ships one canonical implementation in `src/media_bmp_header.rbl`;
the `.rb` load path is a symlink to it and `modules/` symlinks to the same file.
Tests exercise these cases with `try` / `catch`.

## Tests

Run the package tests from this directory:

```bash
rb test tests/media_bmp_header_test.rb
```

The suite covers nominal 24-bit and 32-bit headers, the 12-byte core header,
top-down bitmaps, compression names, palette fields, pixel offsets, dimensions,
signature checks, text input, and failure paths.
