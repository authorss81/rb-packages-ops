# data_base85_ascii

Pure-Redblue Base85 codec supporting Adobe Ascii85 (`<~...~>`), ZeroMQ Z85, and RFC 1924.

## Features

- **Ascii85**: `encode_ascii85` / `decode_ascii85` with `<~...~>` framing, `z` (`0x00000000`) and `y` (`0x20202020`) compression, partial-block padding, whitespace skipping, and 32-bit overflow rejection.
- **Z85**: `encode_z85` / `decode_z85` (strict 4-byte / 5-char blocks) and `encode_z85_padded` / `decode_z85_padded` for arbitrary lengths.
- **RFC 1924**: `encode_rfc1924` / `decode_rfc1924` for arbitrary byte streams and `encode_rfc1924_ipv6` / `decode_rfc1924_ipv6` for 16-byte / 128-bit values.
- **Validation & Detection**: `validate_base85` and `detect_variant`.
