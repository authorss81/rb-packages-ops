# data_base32_codec

Pure Redblue RFC 4648 Base32 codec using the standard uppercase alphabet.
Supports padded and unpadded encoding, strict decoding, validation, exact
byte round-trips, and explicit bounded errors for malformed input.

## API

- `encode_base32(data)` encodes text or a byte list with `=` padding.
- `encode_base32_nopad(data)` encodes without padding.
- `decode_base32(value, mode)` decodes padded or unpadded text and returns a
  byte list; pass `"text"` as `mode` to require valid UTF-8 text output.
- `decode_base32_nopad(value, mode)` is the unpadded counterpart and accepts
  both padded and unpadded input.
- `validate_base32(value)` returns `yes` or `no` without raising.

Inputs must be ASCII Base32 `A-Z` and `2-7`. Decoders reject invalid
characters, misplaced or incorrect padding, invalid lengths, and non-zero
trailing bits with a catchable error. Empty input encodes to `""`, while empty
or padding-only input decodes to an empty byte list.

## Example

```redblue
import data_base32_codec to B
B.encode_base32("foo")          // "MZXW6==="
B.encode_base32_nopad("foo")    // "MZXW6"
B.decode_base32("MZXW6===")     // [102, 111, 111]
B.validate_base32("MZXW6===")   // yes
```

The alphabet, padding rules, and vectors follow RFC 4648. Behavior is modeled
on Go `encoding/base32`, Python `base64`, and the Rust `data-encoding` crate.
