# sys_byteorder - Endian Read/Write Primitives

Package: `packages/sys_byteorder` (pkg-sys-247)
Concept: `sys_sys_byteorder`

## Scope

Implemented a pure Redblue package for reading and writing signed and unsigned
integers in explicit little-endian, big-endian, and native order.

No `[BLOCKED_BY_CORE]` items were encountered.

## Source

- `src/sys_byteorder.rbl` is the canonical entry point.

Public reads cover 8, 16, 32, and 64 bit widths, both signed and unsigned, with
`_le`, `_be`, and `_native` variants. Every read takes an optional byte offset,
validates the slice and offset first, and raises a catchable
`sys_byteorder: bounds error: ...` when fewer bytes are available than the
target width. Unaligned offsets, empty slices, text inputs (read as UTF-8
bytes), and decimal byte values are covered.

Public writes cover the same widths and orders. Writes check whole-number
inputs, signedness, and width limits, then return the encoded byte list. An
optional target slice and offset replace bytes in a new slice after a bounds
check, so writes cannot silently overrun a target. Negative signed values use
two's-complement encoding.

The full u64 and i64 range uses decimal arithmetic internally. Reads return an
ordinary number inside the exact integer range and an exact decimal above it,
so the maximum u64 value and the minimum/maximum i64 values round-trip without
loss in both endian orders. Native order follows the little-endian convention
used by the Redblue runtime, documented and tested against every little-endian
counterpart. Only public read/write/native functions are exported; helpers and
tables stay private. No-target write padding is capped at 65,536 bytes, and
buffer-first writes require explicit target, offset, and value arguments.

## Tests

`tests/sys_byteorder_test.rbl` covers:

- every required function and the required acceptance vectors;
- signed and unsigned boundaries for all widths;
- maximum u64 and i64 exact round trips in little- and big-endian order;
- unaligned reads, target-slice writes, and buffer-first write calls;
- text and decimal byte inputs;
- native-order aliases;
- empty, short, offset-overrun, negative-offset, invalid-byte, invalid-value,
  and short-target failure paths.

`rb test packages/sys_byteorder/tests/` passes with exit code 0.

## Attribution

The API is modelled on the Rust `byteorder` crate (MIT OR Apache-2.0), Go
`encoding/binary` (BSD-3-Clause), and Python `int.from_bytes` / `int.to_bytes`
(PSF-2.0). The implementation is original pure Redblue with no FFI shims,
native extensions, external processes, placeholders, or TODOs.
