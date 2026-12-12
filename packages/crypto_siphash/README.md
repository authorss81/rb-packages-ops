# crypto_siphash

Pure Redblue implementation of SipHash-2-4 and SipHash-1-3: fast keyed
64-bit hashes with 128-bit keys, little-endian message words, one-shot and
streaming APIs, and safe handling of partial tail blocks.

## Usage

```redblue
import crypto_siphash to S

set key to [0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15]

# One-shot, default output is lowercase hexadecimal.
set tag to S.siphash24(key, "hello")
set tag13 to S.siphash13(key, [104,101,108,108,111])

# Streaming; arbitrary chunk boundaries produce the one-shot result.
set state to S.siphash_key_from_bytes(key, "13")
set state to S.siphash_hash(state, "hel")
set state to S.siphash_hash(state, "lo")
set tag_streamed to S.siphash_finish(state)
```

Keys must be exactly 16 bytes (as a list of byte values or a 16-character
text string). Any other key length raises a catchable `RuntimeError`.

## Functions

- `siphash24(key, data, style)` / `siphash13(key, data, style)` — one-shot hash.
- `siphash_key_from_bytes(key, variant)` — create a streaming state; variant
  defaults to SipHash-2-4 and accepts `"24"`/`"2-4"` or `"13"`/`"1-3"`.
- `siphash_hash(state, data, option, style)` — absorb more data. The overloaded
  form `siphash_hash(key, data, variant, style)` hashes in one call.
- `siphash_finish(state, style)` — finalize and return the tag.

`style` may be `"hex"` (default), `"decimal"`, `"number"`, `"pair"`,
`"bytes"` (big-endian), `"little_bytes"`, or `"record"`. Convenience wrappers
include `siphash13_hex`, `siphash24_hex`, `siphash13_decimal`,
`siphash24_decimal`, `siphash13_bytes`, `siphash24_bytes`,
`siphash_finish_hex`, `siphash_finish_decimal`, and `siphash_finish_bytes`.

The 64-bit state is represented with two exact 32-bit limbs, so addition,
rotation, and XOR remain exact integers. Partial final blocks read only the
bytes supplied by the caller, and streaming state buffers 0–7 trailing bytes
plus the total message length.

## Test vectors

With key `00 01 02 ... 0f` and message bytes `00 01 02 ...`:

| bytes | SipHash-2-4 | SipHash-1-3 |
| ---: | --- | --- |
| 0 | `726fdb47dd0e0e31` | `abac0158050fc4dc` |
| 1 | `74f839c593dc67fd` | `c9f49bf37d57ca93` |
| 7 | `ab0200f58b01d137` | `d3927d989bb11140` |
| 8 | `93f5f5799a932462` | `369095118d299a8e` |

The tests also cover every tail length from 1 through 7 for SipHash-1-3,
all 16-byte-prefix vectors for both variants, every single-cut streaming split,
mixed multi-chunk patterns, empty messages, and invalid key lengths.

## Attribution

The SipHash algorithm is by Jean-Philippe Aumasson and Daniel J. Bernstein.
API and edge-case behaviour are modeled on the public SipHash reference
implementation, Rust `siphasher` (MIT/Apache-2.0), Go `dchest/siphash`
(BSD-2-Clause), and Python's siphash support (MIT). This implementation is
original pure Redblue with no native code, FFI shims, or external processes.
