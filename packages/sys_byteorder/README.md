# sys_byteorder

Pure Redblue endian read/write primitives for signed and unsigned integers.

## Features

- Unsigned and two's-complement signed values at 8, 16, 32, and 64 bits.
- Explicit little-endian and big-endian functions plus native-order aliases.
- Reads reject empty, short, or out-of-range slices with a catchable
  `sys_byteorder: bounds error: ...` message and never access out of bounds.
- Unaligned offsets and text inputs (read as UTF-8 bytes) are supported.
- Writes return byte lists and can replace bytes inside a target slice at a
  checked offset, returning a new slice.
- Exact decimal arithmetic for the full 64-bit range. Values above the safe
  host integer range should be passed as decimals.
- No FFI, native extensions, external processes, placeholders, or TODOs.

## Reads

```redblue
import sys_byteorder to B

B.read_u16_le([0x34, 0x12])                  // 0x1234
B.read_u32_be([0x00, 0x00, 0x01, 0x00])      // 256
B.read_i32_be([0xFF, 0xFF, 0xFF, 0xFF])      // -1
B.read_u16_le([0xAA, 0x34, 0x12, 0xBB], 1)   // 0x1234
B.read_u64_be(bytes, 3)                      // exact value or decimal
```

Every read accepts an optional zero-based byte offset. A read whose width would
cross the end of the slice fails through the normal Redblue try/catch path.

## Writes

```redblue
import sys_byteorder to B

B.write_i16_le(-1)                           // [255, 255]
B.write_u64_le(1)                            // [1, 0, 0, 0, 0, 0, 0, 0]
B.write_u16_be(0x1234, [0, 0, 0, 0], 1)      // [0, 0x12, 0x34, 0]
B.write_u64_le(decimal.from_text("18446744073709551615"))
```

Each write takes the value first, followed by an optional target slice and
optional offset. For convenience, a target-first call such as
`B.write_u16_le(buffer, offset, value)` is also accepted; buffer-first calls
require all three positions explicitly (target, offset, value) so an explicit
`nothing` value is rejected instead of being reinterpreted. No-target writes
that pad with leading zero bytes are capped at 65,536 bytes of padding to keep
huge offsets bounded.

## Native order

`*_native` functions follow the little-endian convention used by the Redblue
runtime. This invariant is documented in the source and checked by the test
suite: every native read/write matches its little-endian counterpart.
`native_is_little_endian()` reports `yes` and `endian_name()` reports
`"little"`.

## API

Reads: `read_u8`, `read_i8`, and `read_{u,i}{16,32,64}_{le,be,native}`.

Writes: `write_u8`, `write_i8`, and `write_{u,i}{16,32,64}_{le,be,native}`.

Only the public read, write, and native-order query functions are exported;
internal helpers and lookup tables remain private module state.

## Attribution

The API is modelled on the Rust `byteorder` crate (MIT OR Apache-2.0), Go
`encoding/binary` (BSD-3-Clause), and Python `int.from_bytes` / `int.to_bytes`
(PSF-2.0). The implementation is original pure Redblue.
