# media_png_chunk — PNG Chunk Parsing & CRC-32 Validation

Package: `packages/media_png_chunk` (pkg-media-222)
Concept id: `media_media_png_chunk`

## Implementation

Canonical source: `src/media_png_chunk.rbl`. The original
`src/media_png_chunk.rb` is preserved unchanged for compatibility. Both the
package-local and repository-root `modules/` trees expose the module through
`.rbl` and `.rb` symlinks, with `.rbl` preferred by the loader.

Exports (unchanged API):

- `is_png_signature` — checks the eight-byte PNG signature without raising.
- `chunk_type` — reads a four-letter type from a record, raw bytes, a chunk, or
  a whole PNG, validating ASCII letters and the uppercase reserved bit. Raw
  four-byte types are recognised with or without an explicit offset.
- `decode_png_chunk` — decodes one chunk envelope, exposes every offset/alias,
  the chunk flag bits, and the stored/computed CRC, and can defer CRC work.
- `parse_png_header` — validates the IHDR envelope, dimensions, bit depth,
  color type, compression, filter, and interlace fields.
- `read_png_chunks` — walks the whole file, enforces chunk ordering and
  palettes, and stops after IEND.
- `png_crc32` — zlib/PNG CRC-32 (polynomial `0xEDB88320`).

### Slice 2 hardening

- Unknown critical chunks (uppercase first letter other than IHDR/PLTE/IDAT/
  IEND) are rejected with a descriptive `Runtime` error; unknown ancillary
  chunks remain valid and are returned in file order.
- `tRNS` is validated per the specification: at most one, before IDAT,
  forbidden for color types 4 and 6, exactly 2 bytes for grayscale, exactly
  6 bytes for truecolor, and between 1 and the PLTE entry count for indexed
  images (after PLTE). When a PLTE chunk is present for any color type it must
  precede tRNS, and grayscale/truecolor samples must not exceed `2^bit_depth - 1`.
- Palette boundaries are enforced for every indexed bit depth, including the
  256-entry/768-byte maximum and non-multiple-of-three rejection.
- Existing checks remain: signature, envelope truncation, `2^31 - 1` length
  limit, four-letter type rules, reserved bit, IHDR field combinations,
  duplicate IHDR/PLTE, PLTE/IDAT ordering, consecutive IDAT, non-empty IDAT,
  empty IEND, and optional CRC verification.
- All malformed paths raise a catchable `Runtime` error prefixed with
  `media_png_chunk:` before returning partial data.

Attribution and upstream references live in `rb.toml`.

## Tests

- `tests/media_png_chunk_test.rbl` — canonical preserved suite (50 tests).
- `tests/media_png_chunk_test.rb` — preserved original suite (50 tests).
- `tests/media_png_chunk_hardening_test.rbl` — Slice 2 hardening suite
  (7 tests: unknown critical/ancillary chunks, tRNS rules, flag bits, palette
  boundaries, CRC vectors, malformed bytes/huge offsets, and a CRC-validated
  multi-thousand-chunk stress gate).
- `tests/media_png_chunk_edge_test.rbl` — additive edge suite (7 tests:
  strict/deferred CRC paths, zero-length tRNS, PLTE eligibility, envelope
  limits, trailing bytes after IEND, chunk-type input shapes, and flag bits).
- `tests/media_png_chunk_spec_test.rbl` — additive specification suite (1 test:
  PLTE-before-tRNS ordering for optional palettes and tRNS sample-range checks
  for 4-bit, 8-bit and 16-bit grayscale/truecolor images).
- `tests/media_png_chunk_robustness_test.rbl` — additive robustness suite
  (7 tests: wrong-typed arguments, IHDR field limits, chunk ordering and
  duplicates, trailing bytes, tRNS boundaries and indexed palette entries,
  envelope aliases/CRC deferral, truncation/hostile lengths, and a
  multi-thousand-chunk linear-time stress gate).
- `tests/media_png_chunk_slice2_test.rbl` — additive Slice 2 edge-matrix suite
  (4 tests: raw four-byte chunk types with an explicit offset, every legal and
  illegal IHDR bit-depth/color-type pair, tRNS sample boundaries for
  1/2/4/8/16-bit images and indexed palettes, optional PLTE eligibility, and
  ancillary/IDAT/IEND ordering).
- `tests/media_png_chunk_slice2_extra_test.rbl` — additive Slice 2 stress suite
  (4 tests: every illegal IHDR compression/filter/interlace byte from 1 through
  255, empty consecutive IDAT segments and all-empty IDAT rejection, PLTE
  placement for optional truecolor and required indexed palettes, and a
  CRC-validated 16 KiB IDAT plus declared-length boundary checks).
- `tests/media_png_chunk_slice2_boundary_test.rbl` — additive Slice 2 boundary
  suite (6 tests: grayscale tRNS sample maxima for 1/2/4/8/16-bit images,
  8/16-bit truecolor tRNS limits, indexed tRNS lengths against one- and
  two-entry palettes, PLTE length boundaries for truecolor images including the
  768-byte maximum and over-long/non-multiple-of-three cases, tRNS rejection for
  both alpha color types, and strict-versus-deferred CRC handling of a corrupt
  IHDR and a corrupt ancillary chunk).
- `tests/media_png_chunk_slice3_test.rbl` — additive Slice 3 hardening suite
  (7 tests: pure helper and argument validation including invalid `verify_crc`
  values, envelope alias/offset fields and deferred CRC mode, chunk-type shapes
  and flag bits, `2^31 - 1` dimension equality limits, duplicate/ordering and
  terminal-chunk rules, indexed palette and tRNS capacity boundaries, and an
  exhaustive strict-prefix truncation plus trailing-byte/multi-hundred-chunk
  stress gate).
- `tests/media_png_chunk_slice3_extra_test.rbl` — additive Slice 3 edge matrix
  suite (7 tests: non-IHDR leading chunks plus exhaustive header-prefix
  truncation, envelope/CRC boundaries with deferred CRC, the empty/non-empty
  IDAT ordering matrix and ignored post-IEND bytes, indexed palette capacity at
  bit depths 2/4 plus the full tRNS compliance matrix, all eight legal chunk
  flag combinations with CRC reference vectors, wrong-typed argument rejection
  across every export, and a CRC-validated 703-chunk chain plus a 32 KiB IDAT
  and a 100-segment split IDAT stress gate).
- `tests/media_png_chunk_slice2_hardening_test.rbl` — additive Slice 2
  hardening suite (4 tests: zero-length envelope and empty-payload CRC
  boundaries, terminal/ordering rules for duplicate PLTE, non-consecutive
  IDAT, unknown critical chunks and post-IEND trailing bytes, IHDR dimension
  and compression/filter/interlace limits at `2^31 - 1`, and a CRC-validated
  602-chunk chain with a 100-segment split IDAT under deferred CRC).
- `tests/media_png_chunk_slice4_edge_test.rbl` — additive Slice 4 edge suite
  (6 tests: declared lengths at the exact `2^31` boundary, explicit offsets and
  out-of-range chunk positions, post-IEND data isolation, full 256-entry
  indexed palette/tRNS capacity at 8-bit and 16-entry capacity at 4-bit, a
  corrupt IDAT CRC under strict and deferred modes, and a corrupt IHDR CRC
  across default, strict and deferred header/file parsing).
- `tests/media_png_chunk_slice3_ascii_boundary_test.rbl` — additive Slice 3
  ASCII boundary suite (3 tests: every ASCII letter in each legal chunk-type
  position, rejection of every lowercase reserved-bit letter and every boundary
  non-letter byte at each position, and a CRC-validated chunk carrying all 256
  byte values through both the envelope decoder and the whole-file reader).
- `tests/media_png_chunk_slice3_edgecases_test.rbl` — additive Slice 3 edge
  suite (4 tests: hostile signature/type shapes and record offsets, every
  truncated envelope prefix plus `2^31` declared-length boundaries and
  deferred CRC reporting, indexed palette/tRNS ordering and capacity failures,
  and the `2^31 - 1` dimension limit with a CRC-validated 266-chunk chain,
  split IDAT data, and all 256 byte payload values).
- `tests/media_png_chunk_slice3_matrix_test.rbl` — additive Slice 3 matrix
  suite (6 tests: every legal IHDR color/depth pair through both header and
  whole-file readers, the exhaustive illegal depth/color cross-product, CRC-32
  reference vectors and every supported input shape plus invalid-element
  rejection, per-chunk envelope/alias/offset agreement with deferred CRC, the
  signature predicate over hostile shapes, and every byte-prefix truncation of
  a valid seven-chunk indexed PNG).

Two assertions in the Slice 3 hardening suite were corrected to exercise real
failure paths: a lowercase third type byte (`IHdR`) for the reserved-bit check
and a non-integral CRC byte (`1.5`) for byte validation.

Test helper functions use a per-suite name prefix: the Redblue runtime can
mis-resolve a local function name that is redefined across several `test`
blocks in one file, so the tRNS suite avoids reusing `mpc_r_chunk`. This is a
test-authoring workaround only; the package API and behaviour are unchanged.

`ops-core/verify.sh media_png_chunk` runs all eighteen test files and exits 0.

No `[BLOCKED_BY_CORE]` items.
