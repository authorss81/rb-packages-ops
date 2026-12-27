# media_exif_orient

Pure Redblue reader for the EXIF orientation tag in TIFF-structured APP1 data.
It accepts either raw TIFF bytes or a JPEG APP1 payload beginning with the
six-byte `Exif\0\0` identifier, handles both little-endian (`II`) and big-endian
(`MM`) TIFF headers, and maps the eight standard orientation values to their
pixel transforms. There are no host FFI shims and no external dependencies.

Concept id: `media_media_exif_orient`

The layout follows the TIFF 6.0 and Exif 2.32 specifications. The validation
rules are informed by the Rust `tiff` and `kamadak-exif` crates (MIT), Python
Pillow (MIT-CMU), and `golang.org/x/image` (BSD-3-Clause).

## Install and import

```redblue
import media_exif_orient to E
```

Every function accepts text (read as UTF-8 bytes) or a list of byte values from
`0` to `255`. TIFF offsets are interpreted relative to the start of the TIFF
header, which is byte 0 for raw TIFF data and byte 6 for an `Exif\0\0` APP1
payload.

## Header and IFD access

### `parse_tiff_header(data)`

Validate the TIFF byte-order mark (`II` or `MM`), the magic number `42`, and the
first IFD offset. Returns a record with `byte_order`/`endian`/`endianness`,
`little_endian`, `byte_order_mark`, `magic`, `ifd_offset`, `first_ifd_offset`,
`tiff_start`, `exif_start`, `has_exif_prefix`, `available`, and `length`. When a
header record is supplied, its validated `length` and `available` fields are
preserved in the result (or `nothing` when omitted).

Truncated headers, invalid byte-order marks, wrong magic numbers, offsets that
point inside the header, and offsets beyond the buffer raise catchable errors.

```redblue
set header to E.parse_tiff_header([73, 73, 42, 0, 8, 0, 0, 0, 0, 0, 0, 0, 0, 0])
expect header.byte_order to be "little"
expect header.ifd_offset to be 8
```

### `read_ifd_entry(data, ifd_offset, index)`

Read one 12-byte IFD entry after bounds-checking the IFD offset, entry count,
entry index, and the mandatory 4-byte next-IFD pointer. Accepts
`read_ifd_entry(data, header, ifd_offset, index)` for explicit header records.
Returns `tag`, `type`,
`type_name`, `count`, `value`, `values`, `inline`, `entry_offset`, `value_offset`,
and related aliases.

Values larger than four bytes are read from their offset relative to the TIFF
header after verifying that the offset is at least `8`, that the entire value
lies inside the buffer, and that the value range does not overlap the IFD
table. External offsets that point into the TIFF header are rejected.

## Orientation

### `find_orientation(data, fallback)`

Return the value of tag `0x0112` (274) from the first IFD. Both byte orders and
an optional `Exif\0\0` prefix are supported. A missing tag (or a header with no
IFD) returns `1`; a present value outside `1` through `8` raises an error. The
optional `fallback` argument overrides the default returned for a missing tag.

```redblue
set orientation to E.find_orientation(data)
expect orientation to be 6
```

### `swap_dimensions(width, height, orientation)`

Return the destination dimensions for an orientation. Orientations `5` through
`8` swap width and height; orientations `1` through `4` do not. The result
contains `width`, `height`, `source_width`, `source_height`, `swapped`,
`swap_dimensions`, `swap_width_height`, and `dimensions`.

Positional scalar arguments always use the documented
`swap_dimensions(width, height, orientation)` order; value-based orientation
guessing is intentionally not performed. Orientation-first calls must pass a
`{width, height}` record (`swap_dimensions(orientation, {width, height})`), and a
`{width, height}` record may also be passed with a trailing orientation. Two
unspecified-orientation arguments are treated as width and height when the
first value is not orientation-like; pass the orientation explicitly (or a
`{width, height}` record) when the width is itself from `1` through `8`, because
an ambiguous two-argument orientation call is rejected. Dimensions must be
positive finite whole numbers no greater than `65535`, the maximum supported
media dimension; zero, negative, fractional, non-finite, and oversized values
are rejected. Capping at `65535` also keeps `width * height` within exact
integer precision for common pixel-count calculations.

```redblue
set dims to E.swap_dimensions(800, 600, 6)
expect dims.width to be 600
expect dims.height to be 800
```

### `apply_orientation(orientation, width, height)`

Describe the pixel transform for an orientation. The record includes
`orientation`, `name`/`transform`/`operation`, `description`, `rotate_degrees`,
`flip_horizontal`, `flip_vertical`, `transpose`, `transverse`,
`swap_dimensions`, and both source and destination dimensions.

| Value | Name | Transform | Swaps dimensions |
| ----- | ---- | --------- | ---------------- |
| 1 | `normal` | none | no |
| 2 | `flip_horizontal` | mirror horizontally | no |
| 3 | `rotate_180` | rotate 180 degrees | no |
| 4 | `flip_vertical` | mirror vertically | no |
| 5 | `transpose` | mirror horizontally and rotate 270 degrees clockwise | yes |
| 6 | `rotate_90_cw` | rotate 90 degrees clockwise | yes |
| 7 | `transverse` | mirror horizontally and rotate 90 degrees clockwise | yes |
| 8 | `rotate_270_cw` | rotate 270 degrees clockwise | yes |

When the first argument is byte data instead of an orientation number,
`apply_orientation(data, width, height)` reads the orientation with
`find_orientation` first. Dimensions may be omitted.

```redblue
set transform to E.apply_orientation(6, 800, 600)
expect transform.name to be "rotate_90_cw"
expect transform.width to be 600
expect transform.height to be 800
```

## Errors

The parser rejects truncated headers, invalid byte-order marks, wrong magic
numbers, IFD offsets outside the buffer, entry counts that exceed the buffer,
truncated entry tables and next-offset fields, malformed or cyclic next-IFD
pointers, external value offsets inside the header, values overlapping the IFD
table, or ranges outside the buffer, unknown field types and unsupported
orientation field types, zero-denominator rational or srational values,
duplicate orientation tags, header-record metadata that does not match the
buffer bytes, inputs larger than 64 KiB, decode amplification beyond the
64 KiB external-value budget, and orientation values outside `1` through `8`.
`find_orientation` structurally validates every entry but skips decoding
unrelated entries, including valid FLOAT and DOUBLE tags; it still rejects
zero-denominator RATIONAL and SRATIONAL values in unrelated entries so semantic
validation matches `read_ifd_entry`, and enforces a hard budget on declared
external value bytes and decoded value counts. Header-record offsets are
normalized so signed zero is treated as canonical zero.
All failures are catchable Redblue runtime errors prefixed with
`media_exif_orient:` on standard Redblue hosts with assertions enabled. Fail-closed
fallbacks also require that an assert-disabled host raise package-prefixed
missing-field lookup errors (or otherwise keep assertions active); hosts whose
missing-record-field lookup silently returns `nothing` cannot preserve the
package-prefixed error text after assertions are compiled out.
