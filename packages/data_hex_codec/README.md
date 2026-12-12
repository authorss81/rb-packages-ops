# data_hex_codec

Pure Redblue hexadecimal (RFC 4648 Base16) encoder and decoder. Every input
byte becomes exactly two ASCII hexadecimal characters, and decoding returns the
exact original byte list. The package has no FFI, native extensions, external
processes, or placeholder code.

## Install and import

```redblue
import data_hex_codec to H
```

Encoders accept either text, which is encoded as its UTF-8 bytes, or a list of
whole-number byte values from `0` to `255`. Decoders return a byte list by
default so arbitrary binary data round-trips losslessly. An optional output mode
of `"text"` or `"string"` asks the decoder for UTF-8 text instead.

## Required API

### `hex_encode(data, style)`

Returns lowercase hexadecimal text. Pass `yes`, `"upper"`, `"uppercase"`,
`"on"`, or `"true"` as the optional second argument for uppercase output. Pass
`no`, `"lower"`, `"lowercase"`, `"off"`, or `"false"` for lowercase output.
Style names are trimmed, are case-insensitive, and are limited to 64
characters. There are always exactly two characters per input byte.

```redblue
expect H.hex_encode("abc") to be "616263"
expect H.hex_encode([0, 15, 16, 255]) to be "000f10ff"
expect H.hex_encode([0, 15, 255], "upper") to be "000FFF"
expect H.hex_encode("café") to be "636166c3a9"
expect H.hex_encode("") to be ""
```

### `hex_encode_upper(data)`

Always returns uppercase hexadecimal text.

```redblue
expect H.hex_encode_upper([0, 15, 16, 255]) to be "000F10FF"
expect H.hex_encode_upper("café") to be "636166C3A9"
```

### `hex_decode(value, mode)`

Decodes an even number of hexadecimal digits, accepting either letter case. The
default result is a byte list. Pass `"text"` or `"string"` to require UTF-8 text,
or `"bytes"` / `"byte"` / `"list"` to require the byte list explicitly. Output
mode names are trimmed, are case-insensitive, and are limited to 64 characters.

```redblue
expect H.hex_decode("") to be []
expect H.hex_decode("000f10ff") to be [0, 15, 16, 255]
expect H.hex_decode("DEADBEEF") to be [222, 173, 190, 239]
expect H.hex_decode("616263", "text") to be "abc"
expect H.hex_decode("636166c3a9", "string") to be "café"
```

Odd-length input, non-hex digits, embedded whitespace, non-ASCII characters, and
non-text input raise a catchable Redblue runtime error. No partial byte list is
returned. Empty text is valid and decodes to the empty byte list.

### `hex_decode_upper(value, mode)`

A strict uppercase decoder. Digits `0` through `9` are accepted, uppercase
letters `A` through `F` are accepted, and lowercase letters are rejected. The
optional output mode behaves like `hex_decode`.

```redblue
expect H.hex_decode_upper("DEADBEEF") to be [222, 173, 190, 239]
expect H.hex_decode_upper("000F10FF") to be [0, 15, 16, 255]
```

### `hex_is_valid(value)`

Answers `yes` when `value` is text containing an even number of hexadecimal
digits in either letter case, otherwise `no`. The empty string is valid. Odd
lengths, whitespace, prefixes such as `0x`, invalid characters, and non-text
values are invalid. This function never raises for bad input.

```redblue
expect H.hex_is_valid("") to be yes
expect H.hex_is_valid("DEADBEEF") to be yes
expect H.hex_is_valid("deadbeef") to be yes
expect H.hex_is_valid("0g") to be no
expect H.hex_is_valid("abc") to be no
expect H.hex_is_valid(" 00") to be no
expect H.hex_is_valid(42) to be no
```

### `hex_is_valid_upper(value)`

The strict uppercase counterpart to `hex_is_valid`. Answers `yes` only for text
containing an even number of digits where letters are uppercase `A` through `F`;
lowercase letters are rejected. Digits `0` through `9`, the empty string, and
mixed digits remain valid. The function never raises for bad input.

```redblue
expect H.hex_is_valid_upper("") to be yes
expect H.hex_is_valid_upper("0123456789ABCDEF") to be yes
expect H.hex_is_valid_upper("DEADBEEF") to be yes
expect H.hex_is_valid_upper("deadbeef") to be no
expect H.hex_is_valid_upper("DeadBeef") to be no
expect H.hex_is_valid_upper(42) to be no
```

### `hex_encoded_len(size)`

Returns exactly `2 * size` for a non-negative whole-number byte count. Negative,
fractional, non-numeric, and sizes too large to double safely raise a catchable
error instead of overflowing or producing a misleading length. Whole-number
`decimal` values are also accepted.

```redblue
expect H.hex_encoded_len(0) to be 0
expect H.hex_encoded_len(1) to be 2
expect H.hex_encoded_len(4096) to be 8192
expect H.hex_encoded_len(decimal.from_text("8")) to be 16
```

### `hex_decoded_len(size)`

The inverse of `hex_encoded_len`: returns exactly `size / 2` for an even
non-negative whole-number count of hexadecimal characters. Odd counts,
negative values, fractions, non-numeric input, and values beyond the safe
integer range raise a catchable error.

```redblue
expect H.hex_decoded_len(0) to be 0
expect H.hex_decoded_len(2) to be 1
expect H.hex_decoded_len(8192) to be 4096
expect H.hex_decoded_len(decimal.from_text("8")) to be 4
expect H.hex_decoded_len(H.hex_encoded_len(4096)) to be 4096
```

### `hex_normalize(value)` and `hex_normalize_upper(value)`

Validate hexadecimal text and return its canonical lowercase or uppercase
form. Both accept either input letter case, raise on malformed input, and are
idempotent. They are useful for comparisons, cache keys, and canonical storage.

```redblue
expect H.hex_normalize("DEADBEEF") to be "deadbeef"
expect H.hex_normalize("DeAdBeEf") to be "deadbeef"
expect H.hex_normalize_upper("deadbeef") to be "DEADBEEF"
expect H.hex_normalize(H.hex_normalize("AbCd")) to be "abcd"
```

## Behaviour and edge cases

- Each encoded byte consumes exactly two ASCII characters, including leading
  zero nibbles (`0` encodes as `"00"`).
- `hex_decode(hex_encode(bytes))` returns the original byte list for every byte
  from `0` through `255`, for empty input, and for repeated or leading zero
  bytes.
- `hex_decode` accepts lowercase, uppercase, and mixed-case input;
  `hex_decode_upper` accepts only uppercase letters.
- Errors are raised before any result is returned, so failed decoding never
  yields a partial byte list.
- Encoding and decoding buffers are capped at 16 MiB of input bytes, which is
  32 MiB of hexadecimal characters. Larger inputs are rejected before any large
  allocation. `hex_encoded_len` independently covers every byte count whose
  doubled value fits safely in a Redblue number.
- Decoding allocates exactly `input_length / 2` output bytes for valid input,
  and input that would produce more than 16 MiB of output is rejected.
- Encoders reject byte lists containing negative, fractional, out-of-range,
  non-number, boolean, decimal, or `nothing` values.
- Decoders and validators reject every non-ASCII character, including accented
  letters, full-width hexadecimal lookalikes, BOMs, and emoji, even when the
  UTF-8 byte length happens to be even.
- Decoded text mode raises when the bytes are not valid UTF-8, including lone
  continuation bytes, overlong forms, surrogate encodings, and code points
  above `U+10FFFF`; byte mode still returns the exact byte list.
- Style and output-mode names must be ASCII, are trimmed, are case-insensitive,
  and are capped at 64 characters before normalization. Non-ASCII option names
  are rejected even when they would trim to a known alias.
- `hex_decoded_len` is exact for every even count up to
  `2 * 4503599627370495` characters, and `hex_normalize` variants validate the
  full input before returning any canonical text.

## Attribution

The alphabet, nibble order, and validation rules follow RFC 4648 Base16. The API
shape is modeled on Go `encoding/hex` (BSD-3-Clause), the Rust `hex` crate
(MIT/Apache-2.0), and Python `binascii` (PSF-2.0). The implementation is original
pure Redblue and uses only bounded integer, text, and byte-list operations.

## Tests

The original `.rb` suite is preserved alongside the canonical `.rbl` suite.
Hardening and stress files cover RFC 4648 vectors, all 256 byte values, style
and mode aliases, malformed ASCII and Unicode input, UTF-8 failure modes, byte
list boundaries, chunk boundaries, UTF-8 boundary and invalid-sequence cases,
reported error positions, input immutability, and multi-kilobyte round trips.

```sh
rb test packages/data_hex_codec/tests/data_hex_codec_test.rb
rb test packages/data_hex_codec/tests/data_hex_codec_test.rbl
rb test packages/data_hex_codec/tests/data_hex_codec_hardening_test.rbl
rb test packages/data_hex_codec/tests/data_hex_codec_slice2_hardening_test.rbl
rb test packages/data_hex_codec/tests/data_hex_codec_edge_test.rbl
rb test packages/data_hex_codec/tests/data_hex_codec_stress_test.rbl
rb test packages/data_hex_codec/tests/data_hex_codec_slice3_hardening_test.rbl
rb test packages/data_hex_codec/tests/data_hex_codec_slice3_extra_test.rbl
```

`ops-core/verify.sh data_hex_codec` runs every test file and exits `0`.
