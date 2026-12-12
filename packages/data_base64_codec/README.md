# data_base64_codec

A dependency-free, pure-Redblue implementation of RFC 4648 standard base64 and
URL-safe base64 (base64url). It supports padded and unpadded output, validates
padding and canonical trailing bits, and preserves every byte on round trip.

The package uses only byte-list arithmetic. There are no C or Rust FFI shims,
native extensions, external processes, or placeholders.

## Install and import

The module lives at `src/data_base64_codec.rb`;
`modules/data_base64_codec.rb` is the import path used by `rb test` and
`rb run` from the package directory.

```redblue
import data_base64_codec to B
```

Encoders accept either text, which is encoded as its UTF-8 bytes, or a list of
whole-number byte values from `0` to `255`. Decoders accept text and return a
byte list by default. Pass `"text"` as the optional second argument to require
valid UTF-8 text output. Invalid input raises a catchable runtime error.

## Standard base64

### `base64_encode(data, padded)`

Encodes with the standard alphabet
`ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/`.
Padding is enabled by default. Pass `no`, `"unpadded"`, or `"raw"` to omit
padding, and `yes`, `"padded"`, or `"pad"` to request it explicitly.

```redblue
expect B.base64_encode("") to be ""
expect B.base64_encode("f") to be "Zg=="
expect B.base64_encode("fo") to be "Zm8="
expect B.base64_encode("foo") to be "Zm9v"
expect B.base64_encode("f", no) to be "Zg"
expect B.base64_encode([251, 255]) to be "+/8="
```

### `base64_decode(value, mode)`

Decodes standard base64. Padded and unpadded canonical input are both accepted;
any padding that is present must be correct. The optional `mode` may be
`"bytes"` (the default) or `"text"`. `"auto"` returns text when the bytes are
valid UTF-8 and a byte list otherwise.

```redblue
expect B.base64_decode("Zg==") to be [102]
expect B.base64_decode("Zg") to be [102]
expect B.base64_decode("Zm9vYmFy", "text") to be "foobar"
expect B.base64_decode("+/8=") to be [251, 255]
```

## URL-safe base64

### `base64_encode_url_safe(data, padded)`

Encodes with the URL-safe alphabet
`ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_`.
Padding is omitted by default because that is the usual RFC 4648 base64url
form. Pass `yes` or `"padded"` to add padding.

```redblue
expect B.base64_encode_url_safe("f") to be "Zg"
expect B.base64_encode_url_safe("f", yes) to be "Zg=="
expect B.base64_encode_url_safe([251, 255]) to be "-_8"
expect B.base64_encode_url_safe([255, 254]) to be "__4"
```

### `base64_decode_url_safe(value, mode)`

Decodes URL-safe base64 with the same padding and output options as
`base64_decode`. Standard-alphabet characters `+` and `/` are rejected.

```redblue
expect B.base64_decode_url_safe("-_8") to be [251, 255]
expect B.base64_decode_url_safe("aGVsbG8", "text") to be "hello"
```

## Validation

### `base64_is_valid(value, variant)`

Returns `yes` or `no` without raising for bad encoded input. By default it accepts
either the standard or URL-safe alphabet, but never a mixture. Pass `"standard"`
or `"url_safe"` as the optional second argument to require one exact alphabet.
Common aliases are accepted case-insensitively, including `"base64"`, `"basic"`,
and `"rfc4648"` for standard, and `"base64url"`, `"base64_url"`, `"url-safe"`,
and `"websafe"` for URL-safe.

```redblue
expect B.base64_is_valid("") to be yes
expect B.base64_is_valid("Zg==") to be yes
expect B.base64_is_valid("-_8") to be yes
expect B.base64_is_valid("+/8=", "standard") to be yes
expect B.base64_is_valid("-_8", "standard") to be no
expect B.base64_is_valid("A") to be no
expect B.base64_is_valid("====") to be no
expect B.base64_is_valid("Zm 9v") to be no
```

Validation rejects invalid alphabet characters, embedded whitespace, misplaced
padding, incorrect padding counts, lengths congruent to one modulo four, and
non-zero trailing bits such as `"Zh"` or `"Zm9"`.

## Encoded length

### `base64_encoded_len(byte_count, padded)`

Returns the exact number of characters the encoder produces for `byte_count`
input bytes. Padding is assumed by default; pass `no` for unpadded length.

```redblue
expect B.base64_encoded_len(0) to be 0
expect B.base64_encoded_len(1) to be 4
expect B.base64_encoded_len(1, no) to be 2
expect B.base64_encoded_len(2, no) to be 3
expect B.base64_encoded_len(3, no) to be 4
```

Negative, fractional, and non-number sizes raise an error. Sizes above the
encoder input cap are rejected rather than risking an imprecise or overflowing
length calculation.

## Size limits

Inputs are bounded so every accepted value completes within the runtime's
per-loop iteration budget: encoded input may be at most 1,000,000 characters,
byte-list input at most 1,000,000 bytes, and text input at most 3,000,000 bytes
(UTF-8). `base64_encoded_len` accepts byte counts up to 1,000,000. Larger inputs
raise a catchable error, and `base64_is_valid` returns `no` for them without
allocating a decoded byte list.

## Errors

All decoder and encoder failures raise an explicit catchable error prefixed with
`data_base64_codec:`. No partial decoded output is returned.

```redblue
set caught to no
try
    B.base64_decode("A")
catch problem
    set caught to yes
end
expect caught to be yes
```

## Attribution

The alphabets and validation rules follow RFC 4648. The API and error behavior
are modeled on Go `encoding/base64` (BSD-3-Clause), Python `base64`
(PSF-2.0), and the Rust `base64` crate (MIT/Apache-2.0). The implementation is
original pure Redblue.
