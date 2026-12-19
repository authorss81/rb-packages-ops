# sys_byteorder

Pure Redblue endian read/write primitives for signed and unsigned integers.

## Features

- Unsigned and two's-complement signed values at 8, 16, 32, and 64 bits.
- Explicit little-endian and big-endian functions plus native-order aliases.
- Reads preflight bounds before touching any byte in both list and text slices,
  so empty, short, or out-of-range slices fail with a catchable
  `sys_byteorder: bounds error: ...` message even when they also contain
  invalid byte values, and never access out of bounds.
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

`*_native` functions detect the host byte order at runtime from kernel-generated
evidence, never from process-controllable mapping pathnames or other spoofable
files. The Windows path-separator runtime contract selects little-endian. On
Linux the package parses the bounded `/proc/version` parenthesized machine token
first (anchored to actual machine fields, with token/piece/line caps and early
conflict exit) and only falls back to anchored `/proc/cpuinfo` machine fields
when that token is absent. It ignores any `/proc/self/maps` path text entirely,
so a process that maps a file under a misleading architecture directory cannot
flip or conflict detection. Missing, oversized, unreadable, ambiguous, or
conflicting runtime evidence fails closed with a `sys_byteorder:` error rather
than silently reading or writing the wrong order; platforms without a trusted
runtime source (such as macOS/BSD without `/proc`) fail closed instead of
guessing. `native_is_little_endian()` reports the detected order as `yes` or
`no`, and `endian_name()` reports `"little"` or `"big"`. Neither query accepts a
caller-supplied order override, so untrusted text cannot spoof native byte
order. `native_order_from_evidence(version_text, cpuinfo_text, maps_text)` is a
pure I/O-free diagnostic that applies the same anchored parser to supplied
evidence and returns `"little"`, `"big"`, `"conflict"`, or `"unknown"`; its third
argument is ignored so callers and tests can verify map-path spoof resistance.
`native_order_from_platform(platform, version_text, cpuinfo_text, maps_text)`
classifies emulated cross-platform scenarios: Windows is little-endian, Linux
uses the anchored evidence classifier, and unknown/Darwin/BSD platforms return
`"unknown"`.

## Validation hardening

- Decimal inputs apply bounded canonical-form guards (length, scale, and
  exponent-form rejection) and early range comparisons before any
  floor/subtraction work, so oversized precision or scale is rejected without
  unbounded arithmetic. Trailing-zero and high-scale valid decimals still
  round-trip correctly.
- All text-to-byte conversions are wrapped so any UTF-8 conversion failure is
  reported as a `sys_byteorder:` package error.
- Non-finite numeric values (NaN, infinities) and values outside the exact
  safe-integer range are rejected before arithmetic or conversion. Decimal
  validation and every decimal range/modulo/division path is guarded so
  malformed or non-finite values fail with a `sys_byteorder:` error.
- Failure paths use a message-prefixed assertion plus several independent
  unconditional runtime-failure guards (text parse, arithmetic, math domain,
  bounds, and call depth), and every caller returns directly through
  `_sbo_fail`, so validation cannot become a silent no-op in optimized hosts
  where assertions are disabled.

## API

Reads: `read_u8`, `read_i8`, and `read_{u,i}{16,32,64}_{le,be,native}`.

Writes: `write_u8`, `write_i8`, and `write_{u,i}{16,32,64}_{le,be,native}`.

Only the public read, write, and native-order functions (including the pure
`native_order_from_evidence` diagnostic) are exported; internal helpers and
lookup tables remain private module state.

## Attribution

The API is modelled on the Rust `byteorder` crate (MIT OR Apache-2.0), Go
`encoding/binary` (BSD-3-Clause), and Python `int.from_bytes` / `int.to_bytes`
(PSF-2.0). The implementation is original pure Redblue.
