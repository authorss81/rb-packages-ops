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

Keys must be exactly 16 bytes, supplied as a list of byte values or as a text
string whose UTF-8 encoding is exactly 16 bytes. Any other key type or length
raises a catchable `RuntimeError` before the key is converted or processed.
A key record may instead provide the four exact 32-bit limbs `k0_lo`, `k0_hi`,
`k1_lo`, and `k1_hi` (all required). If it also carries a `key` field, that
field must decode as exactly 16 bytes matching the four limbs; mismatched or
malformed metadata is rejected.

Text input is hashed as its UTF-8 bytes, never by character index. Message
list and key list inputs are validated and copied on entry, so later caller
mutation cannot change a hash or streaming state.

## Streaming states and validation

A streaming state is an opaque record containing only `{kind, token}` (the
`kind` is `"siphash_state"`). The working SipHash words, partial tail buffer,
absorbed length, and round pair live in a private module registry keyed by
the unguessable token. No raw key or key-word material appears in a state
record, and there are no caller-editable state fields.

State records are validated on every call. Missing or wrong `kind`, missing
or non-text or oversized `token`, unknown/empty tokens, tampered copies, raw
key fields such as `key` or `k0_lo`, and legacy or extra fields such as
`v0_lo`, `buffer`, `length`, `c_rounds`, or `d_rounds` all raise catchable
errors. State records cannot be used as keys in any entry point. Caller
buffers are copied, and finishing a state is idempotent; a state can continue
absorbing data afterwards.

The variant cannot be changed after data has been absorbed, either through
`siphash_hash(state, data, variant)` or through `siphash_finish(state, variant)`.
A variant argument matching the state's own rounds is accepted; a different
variant raises a catchable error.

## Options and overloads

`siphash_hash` has two forms:

- `siphash_hash(state, data, option, extra)` absorbs data into a state. It
  accepts at most one variant option matching the current state (before data
  is absorbed a variant may select the state's rounds); output styles are
  rejected here. Any non-`nothing` fourth argument is rejected rather than
  dropped.
- `siphash_hash(key, data, variant, style)` hashes in one call. The optional
  third argument is either a variant or an output style; when a variant is
  supplied, the optional fourth argument may be an output style. Conflicting
  or extra combinations, such as `("hex", "13")`, `("hex", "decimal")`, or
  `(nothing, "hex")`, raise catchable errors instead of ignoring arguments.

Numeric fields (key limbs, key/data byte values, variants, and round values)
are validated as exact finite whole numbers. Non-numbers, `NaN`/infinities
(where constructible), values outside the safe integer range, fractional
decimals, near-integers such as `1.0000000000000001`, and huge decimals are
rejected with typed errors before `math.floor` or unsafe arithmetic is
performed. Whole-valued decimals such as `1.0` round-trip exactly and are
accepted where an integer is valid.

## Limits and resource notes

- Messages are capped at 4096 bytes (`siphash_max_input()`). List inputs are
  checked against the remaining byte cap before per-byte validation or
  copying. Text inputs early-reject when their character count alone exceeds
  the remaining cap, then convert UTF-8 in bounded 64-character chunks and
  check the byte total after each chunk, so multibyte text cannot force a full
  byte-list materialization before rejection.
- Validation is ordered to reject bad key/state types and lengths before any
  allocation or processing up to the input cap.
- The per-block compression loop is written in pure Redblue and runs in the
  interpreter. The small 4 KiB cap keeps adversarial inputs from monopolizing
  the VM; the implementation still favors streaming or shorter inputs where
  latency matters.
- Streaming states only hold the standard SipHash-1-3 (1/3) or SipHash-2-4
  (2/4) rounds, so forged states cannot request unbounded round loops.

## Security notes (not constant-time)

This is a pure Redblue reference implementation intended for non-secret-key
uses such as hash tables, sharding, and deterministic test vectors. It is
**not constant-time**: key validation, XOR helpers, table lookups, and state
lookups are data- or table-dependent, and the interpreter itself gives no
timing guarantees. State records are opaque handles whose tokens are checked
against the private registry, but this is not a substitute for a vetted
native/platform SipHash or MAC implementation with documented constant-time
behavior when secret-key timing side channels are in scope.

## Functions

- `siphash24(key, data, style)` / `siphash13(key, data, style)` — one-shot hash.
- `siphash_key_from_bytes(key, variant)` — create a streaming state; variant
  defaults to SipHash-2-4 and accepts `"24"`/`"2-4"` or `"13"`/`"1-3"`.
- `siphash_hash(state, data, option, extra)` — absorb more data. The overloaded
  form `siphash_hash(key, data, variant, style)` hashes in one call.
- `siphash_finish(state, style)` — finalize and return the tag.
- `siphash_max_input()` — return the maximum supported message size in bytes
  (currently `4096`).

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
mixed multi-chunk patterns, empty messages, invalid key lengths, opaque state
forgery/tampering rejection, key-record metadata consistency, decimal and
near-integer validation, overloaded-option conflicts, non-ASCII UTF-8 chunk
boundaries, and exact input-cap boundaries.

## Attribution

The SipHash algorithm is by Jean-Philippe Aumasson and Daniel J. Bernstein.
API and edge-case behaviour are modeled on the public SipHash reference
implementation, Rust `siphasher` (MIT/Apache-2.0), Go `dchest/siphash`
(BSD-2-Clause), and Python's siphash support (MIT). This implementation is
original pure Redblue with no native code, FFI shims, or external processes.
