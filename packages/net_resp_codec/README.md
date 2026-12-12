# net_resp_codec

Pure Redblue parser and encoder for Redis RESP2 frames.

## API

- `encode_simple(value)` -> `+OK\r\n`
- `encode_error(value)` -> `-ERR bad\r\n`
- `encode_integer(value)` -> `:42\r\n`
- `encode_bulk(value)` -> `$3\r\nkey\r\n`, with `$-1\r\n` for null
- `encode_array(items)` -> `*2\r\n...`; `encode_array(2)` returns just the header
- `parse_frame(text_or_bytes)` -> frame record
- `is_error(frame)` -> `yes` for an error frame

`parse_frame` returns a record with `kind`, `marker`, `value`, `count`,
`is_null`, `items`, `raw`, `rest`, and `next`. Arrays include their child frame
records in `items`. Bulk payloads that are not valid UTF-8 are returned as byte
lists so binary-safe RESP strings survive a round trip.

## Example

```redblue
import net_resp_codec as RESP

set wire to RESP.encode_array(["SET", "key", "value"])
set frame to RESP.parse_frame(wire)
say frame.kind          // array
say frame.items[1].value // key
```

Malformed frames are refused by failing the parse call; callers can use
`try`/`catch` where they need to recover.

## Tests

```bash
rb test tests/net_resp_codec_test.rb
```
