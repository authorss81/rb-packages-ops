# data_crc32_checksum

Pure Redblue CRC-32 IEEE 802.3 and CRC-32C Castagnoli checksums. Both families
are table-driven, streaming-capable, and use exact modulo 2^32 arithmetic. The
package has no FFI, native extensions, external processes, or generated shims.

## Install and import

```redblue
import data_crc32_checksum to C
```

Data is either text, which is checksummed as its UTF-8 bytes, or a list of
whole-number byte values from `0` to `255`. Whole `decimal` byte values are
accepted as well. Each call accepts at most 32,768 bytes; larger inputs raise a
catchable package error so callers can split work into bounded streaming
chunks.

## Required API

### `crc32_ieee(data, initial)`

Returns the CRC-32 IEEE 802.3 checksum as a whole number from `0` to
`4294967295`. The optional `initial` argument is a previously finalized running
checksum and defaults to `0`.

```redblue
expect C.crc32_ieee("123456789") to be 3421780262
expect C.crc32_ieee("abc") to be 891568578
expect C.crc32_ieee("") to be 0
```

### `crc32_castagnoli(data, initial)`

Returns the CRC-32C Castagnoli checksum as a whole number from `0` to
`4294967295`. The optional `initial` argument behaves as in `crc32_ieee`.

```redblue
expect C.crc32_castagnoli("123456789") to be 3808858755
expect C.crc32_castagnoli("abc") to be 910901175
expect C.crc32_castagnoli("") to be 0
```

### `crc32_update(...)`

Advances a running checksum so that any chunk split matches the one-shot
result. The most common forms are:

```redblue
set value to C.crc32_update(0, "The quick brown ")
set value to C.crc32_update(value, "fox jumps over ")
set value to C.crc32_update(value, "the lazy dog")
expect value to be C.crc32_ieee("The quick brown fox jumps over the lazy dog")

set value to C.crc32_update("1234", 0)
set value to C.crc32_update(value, "56789")
expect value to be C.crc32_ieee("123456789")
```

The first argument may be the running checksum followed by the data, or the
data followed by the running checksum. A third argument selects the algorithm
with `"ieee"`, `"crc32"`, `"castagnoli"`, or `"crc32c"`; when omitted, IEEE is
used. `crc32_update(data)` starts from zero. Empty chunks leave the checksum
unchanged, and `crc32_update(nothing, data)` also starts from zero.

`crc32_init(algorithm)` returns an explicit state record with `algorithm`,
`value`, and `length` fields. `crc32_update(state, data)` then returns a new
state record, and `crc32_final(state)` returns its checksum. A third argument
to `crc32_update(state, data, algorithm)` validates and overrides the record's
algorithm for that update; an override that changes the algorithm is rejected
when the state already contains data.

### `crc32_hex(data, algorithm)`

Returns the checksum as eight lowercase hexadecimal digits, zero-padded on the
left. The optional algorithm argument selects IEEE (default) or Castagnoli.
The aliases `"upper"` and `"uppercase"` produce uppercase digits. A style and an
algorithm may appear in either optional text position, so
`crc32_hex(data, "castagnoli", "upper")` and
`crc32_hex(data, "upper", "castagnoli")` are equivalent.

```redblue
expect C.crc32_hex("123456789") to be "cbf43926"
expect C.crc32_hex("123456789", "castagnoli") to be "e3069283"
expect C.crc32_hex("") to be "00000000"
```

### `crc32_verify(data, expected, algorithm)`

Compares a checksum with `expected` and answers `yes` or `no`. `expected` may be
a whole number, decimal text, hexadecimal text, or `0x`-prefixed hexadecimal
text. Bare all-digit text is always parsed as decimal; bare text containing
`a` through `f` is parsed as hexadecimal; use the `0x` prefix to force
hexadecimal parsing when a hexadecimal checksum contains only digits. Leading
zeros are accepted before the numeric range check. A mismatch returns `no`
without raising. Corrupted or unparseable checksums are also reported as `no`.
Unknown algorithm names, invalid data, and over-limit inputs raise a catchable
package error even when the expected checksum is unparseable.

```redblue
expect C.crc32_verify("123456789", 3421780262) to be yes
expect C.crc32_verify("123456789", "cbf43926") to be yes
expect C.crc32_verify("123456789", "0xCBF43926") to be yes
expect C.crc32_verify("123456789", "cbf43927") to be no
expect C.crc32_verify("123456789", "e3069283", "crc32c") to be yes
```

The algorithm aliases are `ieee`, `crc32`, `crc-32`, `crc32_ieee`,
`crc32/ieee`, `ieee8023`, `802.3`, `iso-hdlc`, `crc-32/iso-hdlc`,
`castagnoli`, `crc32c`, `crc-32c`, `iscsi`, `crc32/iscsi`, and
`crc-32c/iscsi`. Algorithm names are case-insensitive.

## Behaviour and edge cases

- Empty input for either algorithm returns the standard initial/final constant
  `0x00000000`.
- Text is converted with UTF-8, so `"café"` is the five bytes
  `[99, 97, 102, 195, 169]`.
- Byte lists must contain whole numbers (or whole `decimal` values) from `0` to
  `255`; negative, fractional, and out-of-range bytes are refused with a
  catchable error.
- Inputs larger than 32,768 bytes are refused with a catchable error. Text
  whose character count already exceeds the cap is refused before conversion;
  UTF-8 text is otherwise converted first and then refused if its encoded byte
  length exceeds the cap. Byte lists are refused before scanning. Stream large
  payloads in bounded chunks with `crc32_update` when needed.
- Running checksums must be whole numbers from `0` to `4294967295`. A
  streaming state record whose `length` field is not a whole number from `0` to
  `9007199254740991` is refused with a catchable error, and an update that
  would make the length exceed that limit is also refused.
- The IEEE and Castagnoli lookup tables are built once and cached per process.
- All arithmetic stays in the exact integer range below 2^32. Redblue exposes
  no bitwise operators, so XOR is implemented arithmetically with explicit
  modulo-2^32 digit loops.
- The CRC parameters come from the public Rocksoft/Williams catalogue. The API
  is modeled on zlib `crc32`, Python `binascii.crc32`, Go `hash/crc32`, and the
  Rust `crc` and `crc32fast` crates; the implementation is original pure
  Redblue.
- CRC is a non-cryptographic checksum, not an authentication tag. Comparison in
  `crc32_verify` uses ordinary equality and is not intended for secret or
  adversarial verification.
