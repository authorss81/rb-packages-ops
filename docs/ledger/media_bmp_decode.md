# media_bmp_decode — BMP Header Parsing & Pixel Decoding

Package: `packages/media_bmp_decode` (pkg-media-100)
Concept id: `media_media_bmp_decode`

## Implementation

Canonical source: `src/media_bmp_decode.rbl` (the existing
`src/media_bmp_decode.rb` is preserved unchanged for compatibility). Both the
package-local and repository-root `modules/` trees expose the module through
`.rbl` and `.rb` symlinks.

Exports:

- `parse_bmp_header` validates the `BM` signature, declared file size, DIB
  header size, planes, bit depth, compression, palette count, pixel offset,
  dimensions, and 4-byte row stride.
- `row_stride` returns the padded byte length of a row for 24-bit and 32-bit
  pixels at any width.
- `decode_bmp` returns top-down RGBA for uncompressed `BI_RGB` 24-bit and
  32-bit images, flipping bottom-up rows and preserving 32-bit alpha.
- `read_pixel` reads decoded images, raw BMP coordinates, or absolute pixel
  offsets with row-padding validation.
- `to_rgba` converts BGR/BGRA pixels, buffers, records, and decoded images to
  RGBA.

Every malformed signature, header, size, compression, bit depth, offset, or
truncated pixel region raises a catchable `Runtime` error prefixed with
`media_bmp_decode:` before any partial image is returned. A nonzero
`biSizeImage` that is smaller than the padded `row_stride * height` payload is
rejected instead of silently decoding less data than the header describes.

## Tests

- `tests/media_bmp_decode_test.rbl` — canonical suite (27 tests).
- `tests/media_bmp_decode_test.rb` — preserved original suite (21 tests).
- `tests/media_bmp_decode_hardening_test.rb` — preserved hardening suite
  (18 tests).
- `tests/media_bmp_decode_edge_cases_test.rbl` — preserved edge suite
  (4 tests).

All 70 tests pass with `rb test`. `ops-core/verify.sh media_bmp_decode`
iterates the `.rbl` and `.rb` suites and exits 0.

No `[BLOCKED_BY_CORE]` items.
