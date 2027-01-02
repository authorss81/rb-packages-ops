# media_flac_frame

Pure Redblue parser for FLAC frame headers. It reads the 14-bit sync code, the
reserved bit, the blocking strategy, block-size, sample-rate, channel, and
sample-size codes, the optional block-size and sample-rate bytes, and the
UTF-8-coded frame or sample number up to 36 bits. It validates the header
CRC-8 and exposes CRC-16 verification for a complete frame. There are no host
FFI shims, native extensions, or external dependencies.

Concept id: `media_media_flac_frame`

The wire format follows RFC 9639 and the Xiph.Org libFLAC reference
implementation (BSD-3-Clause).

## Installation and imports

```redblue
import media_flac_frame to F
```

Every function accepts either a text value (encoded as UTF-8 bytes) or a list
of byte values from `0` to `255`. Inputs are limited to 1,048,576 bytes.
Per-call interpreted conversion and CRC scanning are bounded to 131,072 bytes
(`work_limit`); the larger input ceiling remains for native header/list
validation and lazy window conversion of the requested byte range. Native
byte-list fast paths validate through the host codec and then re-decode
through it so every returned byte list is a fresh canonical copy of integer
byte values rather than an alias of caller-supplied fields.

## API

### `parse_frame_header(value, offset, options)`

Parses one FLAC frame header and returns a record. `offset` defaults to `0`
and may also be supplied as an `offset` field in an options record. By default
the header CRC-8 is verified. Pass `no` as the second or third argument, or
`{verify_crc8: no}`, to retain the parsed structural fields of a header with a
damaged checksum; public parsing still classifies it as an integrity failure
with `ok: no`, `error_code: "bad_crc8"`, `structural_valid: yes`,
`integrity_valid: no`, and `valid: no`. When a `frame_size` option is supplied,
the CRC-16 of the complete frame is also verified unless `verify_crc16: no` is
given. With `verify_crc16: no`, the declared `frame_size` still enforces header
parsing, truncation, and header-plus-CRC-16 size boundaries, but no CRC-16
payload scan is performed, CRC-16 result fields are `nothing`, and
`crc16_verified` is `no`; an unverified parse is therefore not subject to the
CRC-16 `work_limit`. Because the full-frame integrity check was declined, the
returned status is `ok: no`, `error_code: "unverified_crc16"`,
`structural_valid: yes`, `integrity_valid: no`, and `valid: no` whenever a
declared `frame_size` boundary is present without CRC-16 verification. A
verified CRC-16 mismatch reports `ok: no` and `error_code: "bad_crc16"`.

Invalid input, including these integrity failures, raises a catchable
`media_flac_frame:` runtime error from `parse_frame_header`. Use
`try_parse_frame_header` for the same parse with structured errors instead.

```redblue
set header to F.parse_frame_header([255, 248, 201, 24, 0, 194])
expect header.sample_rate to be 44100
expect header.channels to be 2
expect header.bits_per_sample to be 16
expect header.block_size to be 4096
expect header.crc8_ok to be yes

set frame to [255, 248, 201, 24, 0, 194, 1, 2, 3, 4, 42, 29]
set checked to F.parse_frame_header(frame, {frame_size: 12})
expect checked.crc16_ok to be yes
```

The successful record includes `ok`, `valid`, `sync_code`, `blocking_strategy`,
`blocking_strategy_name`, `variable_blocking`, `fixed_blocking`,
`block_size_code`, `block_size`, `sample_count`, `sample_rate_code`,
`sample_rate`, `sample_rate_from_streaminfo`, `channel_assignment`, `channels`,
`channel_mode`, `stereo`, `left_side`, `right_side`, `mid_side`,
`sample_size_code`, `bits_per_sample`, `bit_depth`, `sample_size_from_streaminfo`,
`number`, `frame_number`, `sample_number`, `number_type`, `number_size`,
`number_start`, `number_end`, `header_size`, `header_end`, `crc8`, `stored_crc8`,
`computed_crc8`, `crc8_ok`, and, when a frame size is supplied, `frame_size`,
`frame_end`, `stored_crc16`, `computed_crc16`, and `crc16_ok`.

Structured failures contain `ok: no`, `valid: no`, `error_code`, `code`,
`error`, `reason`, and `message`. Error codes include `bad_type`,
`invalid_encoding`, `too_large`,
`bad_offset`, `bad_count`, `bad_sync`, `reserved_bit`, `reserved_block_size`,
`bad_block_size`, `bad_frame_size`, `missing_frame_size`, `missing_block_size`,
`reserved_sample_rate`, `bad_sample_rate`, `reserved_channel`,
`reserved_sample_size`, `bad_sample_size`, `truncated_header`, `truncated_number`,
`truncated_block_size`, `truncated_sample_rate`, `truncated_frame`,
`invalid_utf8`, `overlong_utf8`, `bad_crc8`, `unverified_crc16`, `bad_crc16`,
and `work_limit`. Boolean options
must be explicitly `yes` or `no`; passing `nothing` as an option value is
rejected with `bad_options`. Verifying CRC-16 through `parse_frame_header`
options (`verify_crc16`, `verify_frame_crc16`, or `verify_frame`) requires an
explicit `frame_size`; without one the parser fails with `missing_frame_size`
instead of silently assuming the rest of the input is one frame. CRC scans
above the bounded work budget fail with `work_limit` before any byte loop
runs. Unknown option and block-size record schemas are validated by a bounded allowlist
probe: records with unknown fields or more than 64 fields fail closed with a
generic `record keys could not be read` error without enumerating or echoing
untrusted key material. Field labels that must appear in error messages are
sanitized so control, format, bidi, and Unicode separator characters become
`?`, bounded to at most 64 UTF-8 bytes including the `...(truncated)` marker
without splitting a code point. `frame_size` values above the 1 MiB
(`1048576` byte) input cap are rejected with `bad_frame_size`.

### `try_parse_frame_header(value, offset, options)`

Identical to `parse_frame_header` but returns the structured error record
instead of raising.

### `decode_utf8_number(value, offset)` and `decode_utf8_number_at(value, offset)`

Decode the FLAC UTF-8-coded number. `decode_utf8_number` returns the integer.
`decode_utf8_number_at` returns a record with `value`, `next`, `size`, `start`,
and `end_offset`. One-byte through seven-byte encodings are supported, covering
the full 36-bit FLAC range for variable-blocking sample numbers. Fixed-blocking
frame numbers are capped at 31 bits (`2147483647`) by the frame parser.
Continuation bytes, truncation, overlong encodings, and `0xFF` starts are
rejected.

```redblue
expect F.decode_utf8_number([254, 191, 191, 191, 191, 191, 191]) to be 68719476735
set at to F.decode_utf8_number_at([194, 128])
expect at.value to be 128
expect at.next to be 2
```

### `frame_sample_count(block_size_code, extra)`

Returns the inter-channel sample count for a block-size code.

| Code | Samples |
|---|---|
| `0000` | reserved, error |
| `0001` | 192 |
| `0010`-`0101` | 576, 1152, 2304, 4608 |
| `0110` | `extra + 1`, where `extra` is the 8-bit stored value |
| `0111` | `extra + 1`, where `extra` is the 16-bit stored value |
| `1000`-`1111` | 256, 512, 1024, 2048, 4096, 8192, 16384, 32768 |

A record such as `{code: 7, block_size_minus_one: 4095}` is also accepted.
Codes `6` and `7` require the stored `extra` value; reserving code `0` is an
error. Records that combine multiple non-`nothing` code or extra aliases are
rejected as ambiguous rather than resolved by precedence. Explicit `nothing`
aliases are treated as absent, matching positional `frame_sample_count(12,
nothing)`. A record with only
`{block_size: 4096}` is treated as the direct sample count and validated
against the `1` to `65535` range (the FLAC maximum block size). Code `7`
therefore accepts stored values `0` to `65534`; a stored value of `65535`
would encode 65536 samples and is rejected with `bad_block_size` in both
`frame_sample_count` and the header parser. Record fields are validated
strictly: unknown keys produce `bad_block_size_record` and conflicting aliases
produce `ambiguous_block_size_record`. `try_frame_sample_count` returns these
structured errors instead of raising.

### `crc8(value, offset, count)` and `crc16(value, offset, count)`

Compute the FLAC CRC-8 and CRC-16. CRC-8 uses polynomial `0x07`, initial value
`0`, no reflection, and no final XOR. CRC-16 uses polynomial `0x8005`, initial
value `0`, no reflection, and no final XOR. Optional `offset` and `count`
arguments select a slice.

```redblue
expect F.crc8("123456789") to be 244
expect F.crc16("123456789") to be 65256
```

Whole-valued numbers (including `0.0`, `12.0`) are canonicalized to integers
for offsets, counts, frame sizes, block-size codes/extras, and byte lists.
`try_crc8` and `try_crc16` return a structured result (`ok`, `valid`, `value`,
`crc`, `error_code`, `code`, `error`, `reason`, `message`) instead of raising.
An explicit declared `frame_size` is treated as a hard classification
boundary even when it extends past the input: a short header fails as
`bad_frame_size`, while a complete header declaring an oversized frame fails
as `truncated_frame`. Text that cannot be encoded to UTF-8 yields the
structured `invalid_encoding` error instead of throwing from the `try_*`
entry points.

### `verify_frame_crc16(value, frame_size, offset)` and `validate_frame_crc16(...)`

Verify the big-endian CRC-16 stored in the last two bytes of a complete frame.
When `frame_size` or `offset` is omitted, `verify_frame_crc16`,
`validate_frame_crc16`, and `compute_frame_crc16` operate on the whole
remaining input starting at `offset`. The frame must begin with a structurally
valid FLAC header (including valid sync, reserved bits/codes, header CRC-8, and
enough room for the header plus its CRC-16); non-FLAC or two-byte inputs are
rejected instead of being treated as empty-body false accepts. `verify_frame_crc16` returns a structured result
with `ok`, `crc16_ok`, `stored_crc16`, `computed_crc16`, `frame_size`,
`frame_start`, and `frame_end`, or a structured error with the same error
codes used by the parser. `validate_frame_crc16` returns `yes` or `no` without
throwing. `compute_frame_crc16` returns the computed CRC-16 over the frame
excluding its final two bytes and raises on the same structural validation
errors. A corrupted header byte or frame body fails verification.

## Header layout

| Bits | Field |
|---|---|
| 14 | sync code `11111111111110` |
| 1 | reserved, must be `0` |
| 1 | blocking strategy: `0` fixed frame number, `1` variable sample number |
| 4 | block-size code |
| 4 | sample-rate code |
| 4 | channel assignment |
| 3 | sample-size code |
| 1 | reserved, must be `0` |
| 8-56 | UTF-8-coded frame or sample number |
| 0/8/16 | optional block-size value |
| 0/8/16 | optional sample-rate value |
| 8 | header CRC-8 |
| ... | frame body |
| 16 | frame CRC-16 |

Sample-rate codes `0001`-`1011` map to the standard FLAC rates, `0000` means
the rate comes from STREAMINFO, `1100` is an 8-bit value in kHz, `1101` is a
16-bit value in Hz, `1110` is a 16-bit value in tens of Hz, and `1111` is
reserved. Extended sample-rate codes `1100`-`1110` must not encode a zero rate.
Channel assignments `0000`-`0111` are independent channels minus one,
`1000`, `1001`, and `1010` are left/side, right/side, and mid/side stereo, and
`1011`-`1111` are reserved. Sample-size codes `001`, `010`, `100`, `101`, `110`,
and `111` map to 8, 12, 16, 20, 24, and 32 bits, `000` comes from STREAMINFO,
and `011` is reserved. Per RFC 9639, 32-bit sample size (`111`) is invalid with
side-channel stereo decorrelation (channel assignments `1000`-`1010`) because
the side channel requires 33-bit samples; that combination fails with
`bad_sample_size`.

## Attribution

The frame layout and reserved-code rules follow RFC 9639 and libFLAC
(BSD-3-Clause). UTF-8 number and CRC behavior was cross-checked against claxon
(Apache-2.0 OR MIT), Symphonia (MPL-2.0), and dr_flac (public domain or MIT-0).
This package is an original pure Redblue implementation with no upstream source
code and no FFI shims.

### `sanitize_key_label(key)`

Return the error-message-safe form of a field label. Unsafe control, format,
separator, quote, backslash, bracket, and zero-width characters are replaced
with `?`, non-text values return `<non-text-key>`, oversized labels return `?`,
and long labels are truncated to at most 64 UTF-8 bytes with a trailing
`...(truncated)` marker.

### `record_field_read_count()` and `reset_record_field_read_count()`

Diagnostic seams for verifying single-read record snapshots. The counter reports
how many raw caller-record field reads were attempted since the last reset and
never exposes record contents; it lets tests prove option and block-size
consumers resolve every field from one validated snapshot.
