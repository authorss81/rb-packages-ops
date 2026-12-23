# crypto_crc32_checksum

Pure Redblue CRC-32 IEEE 802.3 and CRC-32C Castagnoli checksums. Both CRC
families are table-driven, streaming-capable, and use exact modulo 2^32
arithmetic. The package also exposes Adler-32 and FNV-1a 64-bit helpers. There
are no FFI shims, native extensions, external processes, or generated code.
The single canonical source is `src/crypto_crc32_checksum.rbl`.

## Install and import

```redblue
import crypto_crc32_checksum to C
```

Data is either text, which is checksummed as its UTF-8 bytes, or a list of
whole-number byte values from `0` to `255`. Whole `decimal` byte values are
accepted as well. Each call accepts at most 32,768 bytes; larger inputs raise a
catchable package error so callers can split work into bounded streaming
chunks.

## Required API

### `crc32_ieee(data, initial)` and `crc32_bytes(data, initial)`

Returns the CRC-32 IEEE 802.3 checksum as a whole number from `0` to
`4294967295`. The optional `initial` argument is a previously finalized running
checksum and defaults to `0`. `crc32_bytes` is an alias for `crc32_ieee`.

```redblue
expect C.crc32_ieee("123456789") to be 3421780262
expect C.crc32_bytes("abc") to be 891568578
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
result. The first argument may be the running checksum followed by the data, or
the data followed by the running checksum. A third argument selects the
algorithm with `"ieee"`, `"crc32"`, `"castagnoli"`, or `"crc32c"`; when
omitted, IEEE is used. `crc32_update(data)` starts from zero. Empty chunks
leave the checksum unchanged, and `crc32_update(nothing, data)` also starts
from zero.

```redblue
set value to C.crc32_update(0, "The quick brown ")
set value to C.crc32_update(value, "fox jumps over ")
set value to C.crc32_update(value, "the lazy dog")
expect value to be C.crc32_ieee("The quick brown fox jumps over the lazy dog")
```

`crc32_init(algorithm)` returns an explicit state record with `algorithm`,
`value`, and `length` fields. `crc32_update(state, data)` then returns a new
state record, and `crc32_final(state)` returns its checksum. A third argument
to `crc32_update(state, data, algorithm)` validates and overrides the record's
algorithm for that update; an override that changes the algorithm is rejected
when the state already contains data. Both `crc32_update` and `crc32_final`
reject state records that are missing any of `algorithm`, `value`, or `length`,
and validate all three fields before use, so forged or truncated records fail
closed with a catchable error.

### `crc32_hex(data, option, extra)`

Returns the checksum as eight lowercase hexadecimal digits, zero-padded on the
left. The optional arguments select an algorithm and an output style. The
aliases `"upper"`, `"uppercase"`, and `"upperhex"` produce uppercase digits. A
style and an algorithm may appear in either optional text position, so
`crc32_hex(data, "castagnoli", "upper")` and
`crc32_hex(data, "upper", "castagnoli")` are equivalent. Supplying the same
algorithm or a second numeric initial checksum in both optional positions is
rejected with a catchable error; repeating the style is harmless.

```redblue
expect C.crc32_hex("123456789") to be "cbf43926"
expect C.crc32_hex("123456789", "castagnoli") to be "e3069283"
expect C.crc32_hex("") to be "00000000"
```

### `crc32_verify(data, expected, algorithm)`

Compares a checksum with `expected` and answers `yes` or `no`. `expected` may be
a whole number, decimal text, hexadecimal text, or `0x`-prefixed hexadecimal
text. Bare all-digit text is ambiguous and is accepted as either a decimal or
a hexadecimal checksum when both interpretations fit in 32 bits; use the `0x`
prefix to force hexadecimal parsing or make the intent explicit. Bare text
containing `a` through `f` is parsed as hexadecimal. Leading zeros are accepted
before the numeric range check. For convenience the
arguments may be reversed when unambiguous: a numeric or `decimal` expected
checksum may precede text or byte-list data, and an expected-checksum text may
precede byte-list data. A mismatch returns `no` without raising. Corrupted or unparseable checksums are also reported as `no`.
Unknown algorithm names, invalid data, and over-limit inputs raise a catchable
package error even when the expected checksum is unparseable.

```redblue
expect C.crc32_verify("123456789", 3421780262) to be yes
expect C.crc32_verify("123456789", "cbf43926") to be yes
expect C.crc32_verify("123456789", "0xCBF43926") to be yes
expect C.crc32_verify("123456789", "cbf43927") to be no
expect C.crc32_verify("123456789", "e3069283", "crc32c") to be yes
```

### `verify_checksum(data, expected, algorithm)`

Algorithm-dispatching verifier. It accepts all CRC aliases listed below
(including `crc32`/`ieee` and `crc32c`/`castagnoli`), plus `adler32`/`adler`
and `fnv1a_64`/`fnv1a`/`fnv`; the default is `crc32`. FNV-1a 64 expectations
may be exact `decimal` values, decimal text, or `0x`-prefixed hexadecimal text.
Bare all-digit text is ambiguous and accepted as either decimal or hexadecimal
when both interpretations fit in 64 bits; use the `0x` prefix to force
hexadecimal parsing. Binary `number` expectations for FNV-1a 64 must be exact
whole numbers no larger than `9007199254740991` (2^53 - 1); larger numbers are
already rounded by the interpreter and are rejected as ambiguous, so use
`decimal` or text for full 64-bit values. FNV-1a 64 expectations above
`18446744073709551615` (including long decimal text and large finite numbers)
are treated as an unparseable checksum and return `no` without raising. The
data is still validated first, so invalid or over-limit input raises even when
the expectation is unparseable.

```redblue
expect C.verify_checksum("abc", 891568578) to be yes
expect C.verify_checksum("abc", "352441c2") to be yes
expect C.verify_checksum("abc", 38600999, "adler32") to be yes
expect C.verify_checksum("abc", "e71fa2190541574b", "fnv1a_64") to be yes
```

### `adler32(data)`

Returns the Adler-32 checksum as a whole number from `0` to `4294967295`. The
empty input hashes to `1`.

### `fnv1a_64(data)` and `fnv1a_64_hex(data)`

Return the 64-bit FNV-1a hash as an exact Redblue `decimal` value or as sixteen
lowercase hexadecimal digits. A 64-bit result is larger than an f64 can
represent exactly, so the decimal type preserves every bit; the decimal return
type is an intentional exactness exception to the 32-bit CRC/Adler helpers,
which return `number`.

```redblue
expect decimal.to_text(C.fnv1a_64("")) to be "14695981039346656037"
expect C.fnv1a_64_hex("abc") to be "e71fa2190541574b"
```

## Behaviour and edge cases

- Empty input for either CRC family returns the standard initial/final constant
  `0x00000000`.
- Text is converted with UTF-8, so `"café"` is the five bytes
  `[99, 97, 102, 195, 169]`.
- Byte lists must contain whole numbers (or whole `decimal` values) from `0` to
  `255`; negative, fractional, and out-of-range bytes are refused with a
  catchable error. Non-numeric byte entries and malformed streaming `length`
  fields are rejected before any numeric comparison, so they always raise the
  package-prefixed error instead of a generic interpreter comparison error.
- Inputs larger than 32,768 bytes are refused with a catchable error. Text
  whose character count already exceeds the cap is refused before conversion;
  UTF-8 text is otherwise converted first and then refused if its encoded byte
  length exceeds the cap. The boundary is measured in bytes, so 8,192 emoji
  code points (32,768 encoded bytes) are accepted while one more is refused
  after conversion. Byte lists are refused before scanning. Stream large
  payloads in bounded chunks with `crc32_update` when needed.
- Running checksums must be whole numbers from `0` to `4294967295`. A
  streaming state record must contain valid `algorithm`, `value`, and `length`
  fields; missing or malformed metadata is refused with a catchable error by
  both `crc32_update` and `crc32_final`. A `length` field that is not a whole
  number from `0` to `9007199254740991` is refused, and an update that would
  make the length exceed that limit is also refused. A state may reach exactly
  `9007199254740991`, but adding another byte to that state is rejected.
- Unknown algorithm names are rejected without echoing untrusted caller text,
  and over-long algorithm names are rejected before matching. Algorithm
  matching is case-insensitive and accepts catalogue-style spellings such as
  `crc-32/ieee`, `ieee802.3`, `hdlc`, `crc-32-iso-hdlc`, `crc32/iso_hdlc`,
  `crc_32_c`, `castagnoli32`, `crc32c-iscsi`, `crc32_c_iscsi`, `adler-32`,
  `fnv-1a-64`, and `fnv_1a_64`.
- The CRC lookup tables are built once and cached per process.
- All arithmetic stays in the exact integer range below 2^32. Redblue exposes
  no bitwise operators, so XOR is implemented arithmetically with explicit
  modulo-2^32 digit loops.
- The CRC parameters come from the public Rocksoft/Williams catalogue. The API
  is modeled on zlib `crc32`, Python `binascii.crc32`, Go `hash/crc32`, and the
  Rust `crc` and `crc32fast` crates; the implementation is original pure
  Redblue.
- **Security warning:** CRC-32, CRC-32C, Adler-32, and FNV-1a are
  non-cryptographic checksums, not authentication tags or MACs. They detect
  accidental corruption only and must not be used to authenticate data, derive
  keys, or resist deliberate tampering; an adversary can forge a matching
  checksum trivially. Both `crc32_verify` and `verify_checksum` use a
  best-effort fixed-width comparison that scans every checksum digit without
  early exit, but this is not a cryptographic constant-time guarantee and these
  helpers must never be used for secrets or adversarial authentication.
