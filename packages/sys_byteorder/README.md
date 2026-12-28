# sys_byteorder

Pure Redblue endian read/write primitives for signed and unsigned integers.

## Features

- Unsigned and two's-complement signed values at 8, 16, 32, and 64 bits.
- Explicit little-endian and big-endian functions plus native-order aliases.
- Reads preflight bounds before touching any byte in both list and text slices,
  so empty, short, or out-of-range slices fail with a catchable
  `sys_byteorder: bounds error: ...` message even when they also contain
  invalid byte values, and never access out of bounds. Large text inputs
  reject provably impossible offsets in O(1) via the UTF-8 4-bytes-per-char
  upper bound before any chunk scanning; text targets do the same before
  materializing output.
- Unaligned offsets and text inputs (read as UTF-8 bytes) are supported.
  Reads validate only the requested byte window `[offset, offset + width)`;
  bytes outside that window are never inspected, so an out-of-range value in
  an unread trailing/leading byte does not affect a valid slice read (writes,
  by contrast, validate every target byte because they preserve the whole
  target).
- Writes always return byte lists (never text), and can replace bytes inside a
  target slice at a checked offset, returning a new list slice. A text target
  is converted to its UTF-8 bytes for splicing; the result is still a byte
  list, so a multibyte target keeps its full byte length (for example
  `write_u16_le(1, "€", 0)` returns `[1, 0, 172]`, length 3).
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
`nothing` value is rejected instead of being reinterpreted; an explicit
`nothing` target with a third argument is likewise rejected instead of being
reinterpreted as padding. Target writes with a missing or `nothing` offset are
rejected rather than silently writing at offset 0. Unambiguous explicit forms
are also exported for every width and order: `B.write_u16_le_into(value, target, offset)` writes into a buffer, and
`B.write_u16_le_at(value, offset)` returns a zero-padded slice at an offset;
both reject `nothing` targets/offsets. No-target writes that pad with leading
zero bytes are capped at 65,536 bytes of padding to keep huge offsets bounded.
Target slices (lists or text, both character count and materialized UTF-8 byte
count) are likewise capped at 65,536 units/bytes and fail closed with a
`sys_byteorder:` error before any text-to-byte conversion or output copy.

## Native order

`*_native` functions resolve the process byte order only from an authenticated
runtime contract. The Windows path-separator runtime contract selects
little-endian. On Linux, macOS, BSD, and all other procfs/uname-style runtimes,
live native detection **fails closed** with the catchable error
`sys_byteorder: native byte order cannot be determined on this runtime` instead
of reading `/proc/version`, `/proc/cpuinfo`, `/proc/self/exe`,
`/proc/self/comm`, or `/proc/self/maps`.

This fail-closed design closes two gaps that proc-based guessing cannot: a
renamed user-mode emulator (for example a qemu-user binary copied to a
tokenless path such as `/opt/app`) cannot be distinguished from a native
process by pathname scanning, so host kernel evidence could otherwise return
the wrong guest order; and procfs pseudo-files report size zero, so reading
them cannot be safely memory-bounded before allocation. Removing proc-based
native guessing means a renamed emulator never receives host endianness from
the live API. Callers that need portable behavior must use the explicit
`_le`/`_be` APIs.

The pure, I/O-free diagnostics remain available for trusted caller-supplied
evidence: `native_order_from_evidence` applies the anchored, validated,
bounded parser to supplied kernel evidence; `native_order_from_platform`
classifies explicit platform/kernel scenarios (including emulated platform
names that fail closed); `native_order_from_runtime_evidence` checks supplied
execution markers and maps pathnames for anchored emulator tokens as
negative-only evidence; and `native_order_from_process_maps` is a
non-authoritative structural diagnostic. None of these diagnostics feeds live
native detection. Real-world ELF triplet forms (for example
`x86_64-pc-linux-gnu`, `aarch64-unknown-linux-gnu`, `arm-linux-gnueabihf`,
`mips64-linux-gnuabi64`, `mips64el-linux-gnuabin32`, and `gcc-13.2.0`) are
anchored and validated. MIPS N32 ABI tokens such as `mips64n32`/`mipsn32` are
endianness-neutral and fail closed unless an explicit little-endian marker
(`mipsel`, `mips64el`, `mips64n32el`, `mipsn32el`, or the `...el-...` board
forms) is present; bare `mips`/`mips64` machine names and validated big-endian
MIPS board forms follow the same fail-closed rules. Missing, oversized,
ambiguous, or conflicting supplied evidence returns `"unknown"`/`"conflict"`
instead of guessing.

**Formal emulation-unsafe scope:** `*_native` is emulation-unsafe by contract.
Under user-mode emulation or binary translation, host kernel evidence can
describe a different byte order from the guest process even when the host
kernel files are genuine. Because live detection no longer reads procfs, a
renamed or otherwise undetectable emulator fails closed on non-Windows hosts
rather than returning the host order. Callers that must be correct under
emulation, or on any non-Windows host, should use the explicit `_le`/`_be`
APIs instead of `_native`.

**Unsupported environments (explicit contract):** live `*_native` detection is
unsupported on non-Windows hosts and fails closed with the catchable error
`sys_byteorder: native byte order cannot be determined on this runtime`; there
is deliberately no environment-variable, procfs, rootfs, or uname fallback.
Windows hosts resolve little-endian from the runtime path-separator contract.
Callers that need a static-binary or no-`/proc` guarantee must use the explicit
`_le`/`_be` APIs.

`native_is_little_endian()` reports the detected order as `yes` or `no`, and
`endian_name()` reports `"little"` or `"big"`. Neither query accepts a
caller-supplied order override, so untrusted text cannot spoof native byte
order. `native_order_from_evidence(version_text, cpuinfo_text, maps_text)` is a
pure I/O-free diagnostic that applies the anchored kernel-field parser to
supplied evidence and returns `"little"`, `"big"`, `"conflict"`, or `"unknown"`;
any source-level conflict, ambiguity, or overflow propagates as `"conflict"`
and cannot be masked by other evidence. Its inputs are **trusted kernel
evidence** (such as `/proc/version` and `/proc/cpuinfo` contents), not
untrusted user data. The parser is bounded and anchored (for example it accepts
validated numeric triplet groups such as `x86_64-1-2-3-4-5`), but callers must
not expose it as an untrusted-input security boundary; runtime native detection
does not use it or read procfs. ARM64 `CPU architecture : 8` is not
authoritative because big-endian `aarch64_be` shares it. The third argument is
ignored so callers and tests can verify map-path spoof resistance.
`native_order_from_platform(platform, version_text, cpuinfo_text, maps_text)`
classifies emulated cross-platform scenarios: Windows is little-endian, Linux
and Darwin/BSD use the evidence classifier with conflict propagation and no
OS-only fallback, and unknown platforms return `"unknown"`.
`native_order_from_runtime_evidence(platform, version_text, cpuinfo_text,
execution_markers_text, maps_text)` is the pure runtime classifier: it rejects
boundary-matched emulator tokens in execution/maps evidence (including
hyphen-, dot-, and underscore-renamed forms such as `renamed-qemu-s390x`, and
oversized or non-text markers) as `"unknown"` before applying the platform
classifier.
`native_order_from_process_maps(maps_text)` is a pure, non-authoritative
diagnostic that is never consulted by runtime detection. Rootfs pathnames
(including `/lib`, `/lib64`, and `/usr/lib`) are mutable and attacker-controlled,
so valid maps return `"unknown"` instead of trusting path prefixes or emulator
tokens; only structural bounds (type, size, line count, and line length) can
return `"conflict"`.
`native_order_from_process_probe(version_text, cpuinfo_text, maps_text)` is a
pure fail-closed probe classifier: kernel evidence must resolve an order and
maps must pass structural bounds. Because map pathnames cannot authenticate an
executable, valid maps return `"unknown"`, including renamed dynamically-linked
emulators whose host loader looks little-endian, tokenized/rootfs-spoofed
mappings, and token-less dynamic-loader or static environments. Ambiguous or
conflicting kernel evidence and malformed/oversized maps fail closed as
`"conflict"`.

## Validation hardening

- Decimal inputs are validated with bounded canonical-form guards first:
  canonical length (at most 64 characters), fractional scale (at most 18
  places), digit/sign/dot structure, and exponent/non-finite spellings are
  rejected before any floor/subtraction/multiplication/modulo work. The
  supported 64-bit range is then checked before encode/decode arithmetic.
  Trailing-zero and high-scale valid decimals still round-trip correctly.
- All text-to-byte conversions are wrapped so any UTF-8 conversion failure is
  reported as a `sys_byteorder:` package error. Bounds errors for short text
  (up to 4096 characters) report the exact remaining UTF-8 byte count; for
  larger text an O(1) early reject reports the remaining byte upper bound
  (maximum 4 bytes per character minus offset) instead of scanning the input.
- Non-finite numeric values (NaN, infinities) and values outside the exact
  safe-integer range are rejected before arithmetic or conversion using
  identity/value-self-comparison and finite-range checks (no locale- or
  formatting-sensitive text sniffing). Decimal
  validation and every decimal range/modulo/division path is guarded so
  malformed or non-finite values fail with a `sys_byteorder:` error.
- Failure paths use a message-prefixed assertion plus several independent
  unconditional runtime-failure guards (text parse, arithmetic, math domain,
  bounds, and call depth), and every caller returns directly through
  `_sbo_fail`, so validation cannot become a silent no-op in optimized hosts
  where assertions are disabled.

## API

Reads: `read_u8`, `read_i8`, and `read_{u,i}{16,32,64}_{le,be,native}`.

Writes: `write_u8`, `write_i8`, `write_{u,i}{16,32,64}_{le,be,native}`, plus
explicit `write_u8_into`/`write_u8_at`, `write_i8_into`/`write_i8_at`, and
`write_{u,i}{16,32,64}_{le,be,native}_into`/`_at` forms for every width and
order (all return byte lists and share the same target/offset validation).

Native order: `native_is_little_endian`, `endian_name`, and the pure
diagnostics `native_order_from_evidence`, `native_order_from_platform`,
`native_order_from_runtime_evidence`, `native_order_from_process_maps`, and
`native_order_from_process_probe`.

Only these public read, write, and native-order functions are exported;
internal helpers and lookup tables remain private module state.

## Attribution

The API is modelled on the Rust `byteorder` crate (MIT OR Apache-2.0), Go
`encoding/binary` (BSD-3-Clause), and Python `int.from_bytes` / `int.to_bytes`
(PSF-2.0). The implementation is original pure Redblue.
