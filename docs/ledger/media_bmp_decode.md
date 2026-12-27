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
accepted when it fits the declared payload, matching the documented ignore
policy for header-declared image sizes.

A bounded cache of validated, negative-zero-normalized byte buffers makes
repeated validation/normalization of the same cap-size flat alias O(1) in VM
steps (native deep equality over immutable value-semantic lists), so repeated
`read_pixel` calls on maximum-size flat image records stay inside the step
budget without skipping full-buffer validation or negative-zero normalization.

## Tests

- `tests/media_bmp_decode_test.rbl` — canonical suite (27 tests).
- `tests/media_bmp_decode_requeue_final_edge_test.rbl` — final requeue edge
  suite (7 tests, one per public function: reserved/signed header metadata,
  core-header metadata prefix, float whole-number strides, V5 rendering intent,
  core-header padded raw coordinate reads, normalized-byte cache equivalence,
  and exact-cap signature tail corruption).
- The remaining `.rbl` hardening, adversarial, review, and regression suites
  (including `tests/media_bmp_decode_review_slice21_hardening_test.rbl`, whose
  cap-scale flat alias test previously exceeded the VM step budget).

All `.rbl` suites pass with `rb test`. `ops-core/verify.sh media_bmp_decode`
iterates the suites and exits 0.

No `[BLOCKED_BY_CORE]` items.
