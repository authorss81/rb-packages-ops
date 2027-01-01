# media_flac_frame — Delivery Ledger

Package: `packages/media_flac_frame` (pkg-media-124)
Scope: implement a pure Redblue FLAC frame header parser with header CRC-8,
full-frame CRC-16 verification, UTF-8-coded frame/sample numbers up to 36 bits,
reserved-code rejection, truncation handling, and block-size sample counts.

## Implementation

Source (`src/media_flac_frame.rbl`, the single canonical implementation;
`modules/media_flac_frame.rbl` and `tests/modules/media_flac_frame.rbl` are
symlinks to it for package and test imports, verified by digest-equality
source tests; no legacy `.rb` duplicate ships):

- `parse_frame_header` parses the two-byte sync/reserved/blocking word, the
  block-size and sample-rate codes, the channel assignment, the sample-size
  code, the second reserved bit, the 1–7 byte UTF-8-coded number, the optional
  block-size and sample-rate bytes, and the header CRC-8. It accepts an offset
  or options record and can verify the full-frame CRC-16 when `frame_size` is
  supplied.
- `try_parse_frame_header` returns structured `ok: no` records with specific
  error codes instead of raising.
- `decode_utf8_number` and `decode_utf8_number_at` implement the FLAC UTF-8
  number encoding for all seven widths through the 36-bit maximum. They reject
  continuation-byte starts, invalid continuations, truncation, overlong
  encodings, and `0xFF`.
- `frame_sample_count` covers block-size codes 1–15, requires the stored
  8-bit/16-bit `extra` value for codes 6 and 7, and rejects reserved code 0 and
  out-of-range extras. It also accepts a record form.
- `crc8` and `crc16` implement the FLAC polynomials `0x07` and `0x8005` with
  initial value 0 and no reflection or final XOR. Both accept optional offset
  and count arguments.
- `verify_frame_crc16`, `validate_frame_crc16`, and `compute_frame_crc16`
  expose full-frame CRC-16 verification using the big-endian frame trailer.
- Reserved sample-rate code 15, channel codes 11–15, sample-size code 3, block
  size code 0, and set reserved bits are rejected. Sample-size code 7 is
  treated as 32 bits per RFC 9639. Channel code 0..7 maps to `code + 1`
  channels; codes 8–10 map to two-channel left/side, right/side, and mid/side.

## Tests

`tests/media_flac_frame_test.rb` — 23 tests covering:

- CRC-8/CRC-16 known check vectors, empty input, and slice arguments.
- Every UTF-8 number width, all boundary values, the 36-bit maximum, offset
  decoding, invalid starts, bad continuations, truncation, and overlong forms.
- Every block-size code and 8-bit/16-bit `extra` edge values, plus reserved and
  out-of-range rejection.
- A fixed-block 44.1 kHz stereo 16-bit header with field-by-field assertions.
- Zero sample-rate and sample-size codes deferring to STREAMINFO.
- Mono, left/side, right/side, mid/side, five-channel, 8-bit, 12-bit, 16-bit,
  20-bit, 24-bit, and 32-bit headers.
- Optional block-size code 6/7 and sample-rate code 12/13/14 fields.
- A variable-blocking 36-bit sample number and a smaller variable number.
- Non-zero start-offset parsing.
- Bad sync, set reserved bits, reserved block-size/sample-rate/channel/
  sample-size codes, truncation at every boundary, invalid and overlong UTF-8
  numbers.
- CRC-8 failure on a corrupted header byte while unchecked parsing still
  reports `crc8_ok: no`.
- Full-frame CRC-16 success, body corruption, header corruption, computed CRC
  equality, and truncated frame sizes.
- Malformed input types and CRC-16 frame-size errors.

`tests/media_flac_frame_test.rbl` — canonical Redblue suite with 6 tests
covering the nominal header, every UTF-8 width through 36 bits, reserved-code
and bad-sync rejection, invalid/overlong/truncated UTF-8 numbers, sample-count
edges, CRC-8 validation, and corrupted header/body CRC-16 detection.

`tests/media_flac_frame_edge_test.rbl` — 7 additional boundary and
verification tests covering:

- A 36-bit frame number under fixed blocking plus a complete frame CRC-16.
- Block-size code 6/7 extremes (`256` and `65536` samples) combined with
  sample-rate codes 12/13/14 at their maximum values.
- Precise `reserved_bit`, `bad_sync`, `reserved_channel`, and
  `reserved_sample_size` error codes.
- Precise invalid/truncated/overlong UTF-8 error codes, including offset
  decoding.
- `frame_sample_count` record aliases and rejection of incomplete or
  out-of-range records.
- Offset-based CRC-16 verification without an explicit frame size.
- Independent CRC-8/CRC-16 opt-out behavior and skipped CRC-16 reporting.

`tests/media_flac_frame_hardening_test.rbl` — 6 additional real-world tests
covering:

- Independently checksummed variable-blocking headers with 3-byte and 7-byte
  UTF-8 sample numbers, optional 16-bit block-size, and 16-bit sample-rate
  fields.
- Every valid channel assignment (`0`–`10`) and rejection of reserved codes
  (`11`–`15`), with CRC-valid synthetic headers.
- Every sample-rate code (`0`–`14`) and rejection of reserved code `15`.
- Every valid bit-depth code and rejection of reserved code `3`.
- Every block-size code (`1`–`15`), including 8-bit/16-bit edge values, and
  rejection of reserved code `0`.
- Full-frame CRC-16 verification with a non-zero frame offset and a corrupted
  body byte.

## Verification

- `rb test tests/media_flac_frame_test.rbl` from the package directory:
  6/6 passing, exit 0 (the legacy `.rb` test file has been retired).
- `rb test tests/media_flac_frame_hardening_test.rbl` from the package
  directory: 6/6 passing, exit 0.
- `rb test tests/media_flac_frame_edge_test.rbl` from the package directory:
  7/7 passing, exit 0.
- `ops-core/verify.sh media_flac_frame`: all test files passing, exit 0,
  including black-box UTF-8 chunk-seam, malformed text, exact input cap,
  single-sourced module identity, bounded record probing, canonical byte
  outputs, and exact 131072-byte work-budget/zero-length/end-offset boundary
  coverage.
- No `[BLOCKED_BY_CORE]` items.

## Attribution

Wire-format behavior follows RFC 9639 and libFLAC (BSD-3-Clause), cross-checked
against claxon (Apache-2.0 OR MIT), Symphonia (MPL-2.0), and dr_flac (public
domain or MIT-0). The implementation is original pure Redblue with no upstream
source code, FFI shims, or external processes.
