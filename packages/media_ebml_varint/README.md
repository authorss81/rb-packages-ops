# media_ebml_varint

Pure Redblue codec for EBML Variable-Size Integers (VINTs), the building block
for Element IDs and Element Data Sizes in Matroska, WebM, and other EBML
containers. There are no host FFI shims and no external dependencies.

Concept id: `media_media_ebml_varint`

The wire format follows [RFC 8794](https://www.rfc-editor.org/rfc/rfc8794) and
the Matroska EBML specification.

Canonical source: `src/media_ebml_varint.rbl`. The package-local `modules/` and
repository-root `modules/` trees expose the module through `.rbl` symlinks.

## Installation and imports

```redblue
import media_ebml_varint to E
```

Every read accepts either text (encoded as UTF-8 bytes) or a list of byte
values from `0` to `255`.

## How an EBML VINT is laid out

The first set bit in the first byte is the one-bit marker. The number of zero
bits before it plus the marker gives the total width from one through eight
bytes:

| Width | First byte | Usable data bits |
|---|---|---|
| 1 | `1xxxxxxx` | 7 |
| 2 | `01xxxxxx` | 14 |
| 3 | `001xxxxx` | 21 |
| 4 | `0001xxxx` | 28 |
| 5 | `00001xxx` | 35 |
| 6 | `000001xx` | 42 |
| 7 | `0000001x` | 49 |
| 8 | `00000001` | 56 |

Element IDs keep the marker bit, so the decoded ID is the raw big-endian value
of the encoded bytes. Element Data Sizes strip the marker, so the decoded size
is the VINT_DATA payload. A size whose VINT_DATA is all ones is the reserved
unknown-size sentinel.

Because the all-ones payload is reserved, a known size such as `127` cannot be
written in one byte (which would be `0xFF`); `write_vint` automatically uses
the next width and emits `0x40 0x7F`.

## API

### `read_vint(data, offset, options)`

Decode an Element Data Size VINT and return its marker-stripped numeric value.
The optional `offset` defaults to `0`. Values that fit in a double are returned
as numbers; larger values are returned as exact `decimal` values.

```redblue
expect E.read_vint([0x82]) to be 2
expect E.read_vint([0x41, 0x2C]) to be 300
expect E.read_vint([9, 0x82], 1) to be 2
```

Non-minimal size encodings are rejected by default. RFC 8794 permits padded
sizes, so callers that need to inspect them can pass an options record:

```redblue
expect E.read_vint([0x40, 0x02], 0, {allow_non_minimal: yes}) to be 2
```

The options record also accepts `{lenient: yes}` or `{strict: no}`. The record
may be the second argument instead of `offset`.

### `read_vint_at(data, offset, options)`

Same decode as `read_vint`, but returns a record with the decoded value and its
position. The record contains `value`, `value_decimal`, `raw`, `raw_decimal`,
`width`, `size`, `length`, `start`, `offset`, `next`, `end_offset`, `marker`,
`max`, `unknown`, `is_unknown`, `unknown_size`, `sentinel`, `all_ones`,
`minimal`, and `bytes`.

```redblue
set at to E.read_vint_at([0x41, 0x2C, 7])
expect at.value to be 300
expect at.width to be 2
expect at.next to be 2
expect at.unknown to be no
```

### `write_vint(value, width)`

Encode an Element Data Size VINT and return a byte list. With no width, the
shortest known-size width is chosen and the reserved all-ones payload is
skipped. With an explicit width from `1` to `8`, that width is used exactly;
this is how padded sizes are produced. The value must still fit that width's
known-size range, so a request whose payload would be all ones is rejected:
use `write_unknown_size` to emit the sentinel deliberately.

```redblue
expect E.write_vint(0) to be [0x80]
expect E.write_vint(2) to be [0x82]
expect E.write_vint(127) to be [0x40, 0x7F]
expect E.write_vint(300) to be [0x41, 0x2C]
expect E.write_vint(2, 4) to be [0x10, 0x00, 0x00, 0x02]
```

A shorter form may also be expressed as `write_vint(value, {width: n})`.

### `write_unknown_size(width)`

Write the all-ones unknown-size sentinel at a requested width. The width
defaults to `1`.

```redblue
expect E.write_unknown_size() to be [0xFF]
expect E.write_unknown_size(2) to be [0x7F, 0xFF]
expect E.write_unknown_size(8) to be [0x01, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF]
```

### `read_element_id(data, offset)` and `read_element_id_at(data, offset)`

Decode an Element ID. The marker bit is retained, so the result is the raw
big-endian value of the encoded octets. The `_at` variant returns a record with
`value`, `id`, `raw`, `data` (the stripped VINT_DATA payload), `width`, `size`,
`length`, `start`, `offset`, `next`, `end_offset`, and `bytes`.

```redblue
expect E.read_element_id([0x1A, 0x45, 0xDF, 0xA3]) to be 440786851
expect E.read_element_id([0xBF]) to be 191
expect E.read_element_id_at([0xBF]).width to be 1
```

Element IDs with all-zero VINT_DATA, all-one VINT_DATA, or a longer-than-shortest
encoding are rejected, matching RFC 8794 section 5.

### `read_uint(data, offset, length)`

Read a big-endian unsigned integer of `length` bytes. When `length` is omitted,
the integer runs from `offset` to the end of the data. Lengths above eight bytes
are rejected so the result cannot exceed 64 bits. A zero length is the value
`0`.

```redblue
expect E.read_uint([0x00, 0x00, 0x01, 0x00], 0, 4) to be 256
expect E.read_uint([0x01, 0x02, 0x03], 0, 3) to be 66051
```

### `is_unknown_size(value, width)`

Return `yes` when the value is the all-ones unknown-size sentinel. The function
accepts:

- raw bytes or text, with an optional offset as the second argument;
- a number or decimal with an optional width as the second argument;
- a record returned by `read_vint_at` or `read_element_id_at`.

```redblue
expect E.is_unknown_size([0xFF]) to be yes
expect E.is_unknown_size([0x7F, 0xFF]) to be yes
expect E.is_unknown_size([0x40, 0x7F]) to be no
expect E.is_unknown_size(E.read_vint_at([0xFF])) to be yes
expect E.is_unknown_size(16383, 2) to be yes
```

A bare number does not carry a width, so `is_unknown_size(127)` is `yes` because
`127` is the all-ones payload of a one-byte VINT. Pass the width when the
distinction matters.

## Errors and edge cases

All failures raise a catchable `media_ebml_varint:` runtime error; no read
wraps or panics.

- A `0x00` first byte has no marker within eight bytes and is rejected as a
  zero-length marker.
- A VINT that ends before its declared width is rejected as truncated.
- A write width outside `1..8`, an unsigned integer longer than eight bytes, or
  a size larger than the known-size 56-bit maximum is rejected.
- An explicit write width is checked against that width's known-size capacity,
  so `write_vint` never silently emits the all-ones unknown-size sentinel.
- Size VINTs that could have used a shorter width are rejected by default, but
  can be inspected with `{allow_non_minimal: yes}`.
- Element IDs with all-zero, all-one, or non-shortest VINT_DATA are rejected.
- Byte lists are validated element by element; offsets must be whole and
  non-negative.

## Attribution

The format, marker layout, reserved values, and shortest-encoding rules are
described by RFC 8794 (Extensible Binary Meta Language) and the Matroska EBML
specification. This package is an independent pure-Redblue implementation; it
contains no upstream source code, FFI, or native shim.

## License

MIT
