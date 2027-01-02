# data_varint

A dependency-free, pure-Redblue implementation of LEB128 unsigned varints and
ZigZag signed varints. The package covers the full 64-bit integer range and
accepts either ordinary Redblue numbers or exact `decimal` values for integers
larger than an f64 can represent precisely.

## Install and import

The module lives at `src/data_varint.rb`; `modules/data_varint.rb` is the import
path used by `rb test` and `rb run`.

```redblue
import data_varint to V
```

Encoding functions return a list of byte values from `0` to `255`. Decoding
functions accept either such a byte list or text, which is read as its UTF-8
bytes. Text offsets and lengths are therefore UTF-8 byte offsets, not character
offsets; malformed UTF-8 text is rejected. Inputs are capped at `65536` bytes
(`65536` characters before UTF-8 expansion for text). List decoding validates
and reads only the bytes actually accessed, except for the full validation
performed by `varint_size` on list arguments.

Ordinary number inputs must be finite whole numbers within the exact safe
integer range (`-9007199254740991` through `9007199254740991`). Pass an exact
`decimal` or integer text for larger 64-bit values so no precision is lost.

## Unsigned varints

### `encode_uvarint(value)`

Encode an unsigned whole number from `0` through `18446744073709551615` using
the little-endian base-128 varint format.

```redblue
expect V.encode_uvarint(0) to be [0]
expect V.encode_uvarint(127) to be [127]
expect V.encode_uvarint(128) to be [128, 1]
expect V.encode_uvarint(300) to be [172, 2]
expect V.encode_uvarint(4294967296) to be [128, 128, 128, 128, 16]
```

Negative values, fractional values, and values beyond the unsigned 64-bit range
are refused with a runtime error.

### `decode_uvarint(data, offset)`

Decode one unsigned varint and return its value. The optional `offset` selects
the first byte to read; when omitted it defaults to `0`.

```redblue
expect V.decode_uvarint([172, 2]) to be 300
expect V.decode_uvarint([9, 172, 2], 1) to be 300
```

Decoded values from `-9007199254740991` through `9007199254740991` (the exact
safe-number range) are returned as ordinary numbers. Larger values are returned
as exact `decimal` values so no bits are lost.

## ZigZag signed varints

### `encode_svarint(value)`

Map a signed whole number through ZigZag (`0`, `-1`, `1`, `-2`, `2`, ... become
`0`, `1`, `2`, `3`, `4`, ...) and then write the resulting unsigned varint.

```redblue
expect V.encode_svarint(0) to be [0]
expect V.encode_svarint(-1) to be [1]
expect V.encode_svarint(1) to be [2]
expect V.encode_svarint(-2) to be [3]
expect V.encode_svarint(2) to be [4]
```

The accepted signed range is `-9223372036854775808` through
`9223372036854775807`.

### `decode_svarint(data, offset)`

Read an unsigned varint and reverse the ZigZag mapping.

```redblue
expect V.decode_svarint([1]) to be -1
expect V.decode_svarint([2]) to be 1
expect V.decode_svarint([255, 255, 255, 255, 15]) to be -2147483648
```

The optional `offset` behaves the same as for `decode_uvarint`.

## Size and streaming helpers

### `varint_size(value, signed)`

Return the number of bytes the value occupies. Positive and zero values are
measured as unsigned varints by default. Pass `yes` as the second argument to
force signed measurement for a non-negative value. When `signed` is omitted,
negative values are measured as ZigZag signed varints automatically; explicitly
passing `no` with a negative value is rejected as contradictory.

```redblue
expect V.varint_size(0) to be 1
expect V.varint_size(127) to be 1
expect V.varint_size(128) to be 2
expect V.varint_size(16383) to be 2
expect V.varint_size(16384) to be 3
expect V.varint_size(-65) to be 2
expect V.varint_size(64, yes) to be 2
```

As a convenience, passing an already encoded byte list validates every entry
and the single canonical varint in it, then returns its encoded length; an
empty list returns `0`. The optional `signed` argument must be `yes`, `no`, or
omitted; any other value is rejected.

### `decode_uvarint_at(data, offset)` and `decode_svarint_at(data, offset)`

Decode one value and return a record with `value`, `next` (the offset just after
the varint), and `size` (the number of bytes consumed). These helpers make it
easy to walk a buffer that contains several consecutive varints.

```redblue
set first to V.decode_uvarint_at([172, 2, 7], 0)
expect first.value to be 300
expect first.next to be 2
expect first.size to be 2

set second to V.decode_uvarint_at([172, 2, 7], first.next)
expect second.value to be 7
```

## Behaviour and edge cases

- Byte lists must contain whole numbers from `0` to `255`; any other entry is
  refused with a runtime error.
- Decoding requires canonical minimal LEB128 encoding. Non-canonical encodings
  such as `[128, 0]` or a ten-byte payload with a zero final byte are refused.
- Truncated varints and payloads that exceed 64 unsigned bits (including any
  encoding longer than ten bytes) are refused with a runtime error.
- Negative offsets, non-whole offsets, non-finite offsets, decimal offsets, and
  offsets at or past the end of the buffer are refused.
- Text input is interpreted as validated UTF-8 bytes with byte-based offsets.
  The host validates text on construction and conversion; the package also
  rejects conversion failures as invalid UTF-8 text.
- Inputs larger than `65536` bytes/characters are refused before conversion or
  decode work.
- All arithmetic is pure Redblue and uses `decimal` internally so 64-bit
  boundary values round-trip exactly.
- Only the documented public functions are exported; all `_dv_*` helpers stay
  private to the module.

## Attribution

The wire format and algorithms are the well-known LEB128 varint and ZigZag
encoding used by Go's `encoding/binary` package (BSD-3-Clause), Protocol Buffers
(BSD-3-Clause), and the `unsigned-varint` Rust crate (MIT/Apache-2.0). This
package is an independent pure-Redblue reimplementation with no upstream source
code, FFI, or native shim.

## License

MIT
