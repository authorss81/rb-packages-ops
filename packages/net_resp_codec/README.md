# net_resp_codec

Pure Redblue parser and encoder for Redis RESP2 frames.

## API

- `encode_simple(value)` -> `+OK\r\n`
- `encode_error(value)` -> `-ERR bad\r\n`
- `encode_integer(value)` -> `:42\r\n`; also accepts exact `decimal` values across the signed int64 range
- `encode_bulk(value)` -> `$3\r\nkey\r\n`, with `$-1\r\n` for null
- `encode_bulk(byte_list)` -> binary-safe wire bytes; returns a byte list when the encoded frame is not valid UTF-8
- `encode_bulk_token(value)` -> typed bulk token usable as an `encode_array`/`encode_value` element, preserving binary bulk payloads byte-for-byte
- `encode_array(items)` -> `*2\r\n...`; `encode_array(2)` returns just the header
- `encode_raw(frame)` -> explicit raw-frame token usable as an `encode_array` element; validates that the input is exactly one complete frame
- `parse_frame(text_or_bytes, limits?)` -> frame record
- `default_limits()` -> the hard cap record accepted as `limits`
- `is_error(frame)` -> `yes` only for a valid, single complete error frame or a consistent parsed error frame record
- `is_null(frame)` -> `yes` for a null bulk string or null array

`parse_frame` returns a record with `kind`, `marker`, `value`, `count`,
`is_null`, `items`, `raw`, `rest`, and `next`. Arrays include their child frame
records in `items`. Bulk payloads that are not valid UTF-8 are returned as byte
lists so binary-safe RESP strings survive a round trip. Parsed integers within
the exact IEEE-754 range are numbers; valid RESP2 int64 values outside that
range are exact `decimal` values.

Length headers, integer tokens, and simple/error lines are parsed strictly and
canonically: leading zeros, `+` lengths, `-0`, `-01`, bare CR/LF inside lines,
and non-decimal tokens are rejected. Parsing is bounded by hard limits for line
length, bulk length, array count, total frame bytes, nesting depth, global
node/element counts, and limits-scaled copied raw-frame bytes. `parse_frame`
accepts an optional limits record to lower any cap; raising a cap above its
hard maximum or supplying an unknown limit key is rejected.

Encoders fail closed on unsupported value types rather than stringifying them,
emit canonical integer digits directly without relying on runtime number
formatting, reject non-exact numeric integers beyond the safe IEEE-754 range
(use a `decimal` instead), check line/bulk sizes before conversion or validation,
and enforce the global frame byte budget while assembling arrays in linear time.
`encode_array` accepts `-1`, `0`, and positive counts as both numbers and
decimals. Exact decimal integers (including `1.0`/`-0.0`) are normalized to
canonical integer digits; fractional and non-finite values are rejected.
Byte-list inputs are validated and normalized to integer bytes without aliasing
the caller's list.

`encode_array` never treats a text value or plain list as a pre-encoded frame or
bulletproof binary bulk; plain lists are nested RESP arrays. Use
`encode_raw(valid_frame)` for explicit raw-frame emission, or
`encode_bulk_token(value)` to embed a binary bulk payload and preserve it
byte-for-byte through `parse_frame`/`encode_array` round trips.

## Example

```redblue
import net_resp_codec as RESP

set wire to RESP.encode_array(["SET", "key", "value"])
set frame to RESP.parse_frame(wire)
say frame.kind          // array
say frame.items[1].value // key
```

Malformed frames are refused with a `Runtime failure` whose message is prefixed
with `net_resp_codec:`; callers can use `try`/`catch` where they need to recover.

## Tests

```bash
rb test tests/net_resp_codec_test.rbl
```
