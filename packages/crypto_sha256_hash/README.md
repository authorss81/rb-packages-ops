# crypto_sha256_hash

FIPS 180-4 SHA-256, HMAC-SHA256, and constant-time tag verification written in
pure Redblue. There are no native extensions, FFI bindings, subprocesses, or
placeholder code paths.

The SHA-256 padding and compression follow FIPS PUB 180-4 and RFC 6234. HMAC
follows RFC 2104 and is checked against the RFC 4231 test vectors. The
incremental state layout is modeled on Go `crypto/sha256` and `crypto/hmac`
(BSD-3-Clause); constant-time comparison is modeled on Go `crypto/subtle` and
Python `hmac.compare_digest`.

## Install and import

```redblue
import crypto_sha256_hash to D
```

`packages/crypto_sha256_hash/modules/crypto_sha256_hash.rbl` mirrors the
canonical `src/crypto_sha256_hash.rbl` for `rb test` and `rb run` from the
package directory. The original `src/crypto_sha256_hash.rb` and its `.rb` module
mirror are kept for backward compatibility; both sources contain the same
implementation. The repository-root `modules/crypto_sha256_hash.rbl` symlink
provides the same mirror for `rb test packages/crypto_sha256_hash/tests/<file>.rbl`
from the repository root, as required by `AGENTS.md`.

## Data inputs

Functions that accept data take either:

- text, which is processed as its UTF-8 bytes; or
- a list of whole-number byte values from `0` to `255`.

Invalid byte lists and other value types raise a runtime error instead of being
silently coerced.

## Input size limits

The pure Redblue compression path has a large per-byte cost, so the package
enforces a maximum message size of **4096 bytes**. `sha256_update` checks the
cumulative message length (including bytes from earlier updates) and raises a
`crypto_sha256_hash:`-prefixed runtime error when the limit would be exceeded.
`sha256_digest`, `sha256`, `sha256_bytes`, and `sha256_hex` inherit the same
limit because they call the guarded update path. Inputs of exactly 4096 bytes
are supported; the limit keeps hashing bounded well below the interpreter step
budget.

HMAC entry points also accept caller messages of exactly **4096 bytes**. The
64-byte inner and outer pads are accounted for separately from the caller
message limit, so the HMAC message boundary is 4096 bytes rather than 4032. HMAC
keys may be up to **4096 bytes** before the normal RFC 2104 preprocessing (keys
over 64 bytes are hashed first). `constant_time_eq` likewise accepts inputs up
to 4096 bytes. One byte beyond any of these limits raises the same
package-prefixed size error; `verify_hmac` converts that error to `no`.

## SHA-256

### `sha256(data)`

Returns the SHA-256 digest as 64 lowercase hexadecimal digits. This is the
primary convenience API and is equivalent to the Redblue built-in
`hash.sha256`.

```redblue
expect D.sha256("") to be "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
expect D.sha256("abc") to be "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
expect D.sha256([97, 98, 99]) to be D.sha256("abc")
```

### `sha256_hex(data)`

Alias of `sha256(data)`; returns 64 lowercase hexadecimal digits.

### `sha256_bytes(data)` and `sha256_digest(data)`

Return the 32-byte digest as a list of whole numbers from `0` to `255`.
`sha256_bytes` and `sha256_digest` are equivalent.

```redblue
set digest to D.sha256_bytes("abc")
expect length(digest) to be 32
expect hex.encode(digest) to be D.sha256("abc")
```

### Incremental SHA-256: `sha256_init`, `sha256_update`, `sha256_final`

`sha256_init()` starts a hash. `sha256_update(state, data)` appends data and
returns a new immutable state record. Complete 64-byte blocks are compressed as
they arrive. `sha256_final(state)` returns the 32-byte digest and leaves the
state unchanged. A `nothing` state may be passed to `sha256_update` and
`sha256_final` to mean the empty message.

```redblue
set state to D.sha256_update(nothing, "The quick brown ")
set state to D.sha256_update(state, [102, 111, 120, 32])
set state to D.sha256_update(state, "jumps over the lazy dog")
expect hex.encode(D.sha256_final(state)) to be "d7a8fbb307d7809469ca9abcb0082e4f8d5651e46d3cdb762d02d0bf37c9e592"
```

### `verify_sha256(data, digest)` and `sha256_verify(data, digest)`

Returns `yes` when `digest` is the SHA-256 digest of `data`, and `no`
otherwise. `digest` may be either a text value of exactly 64 hexadecimal digits
(case-insensitive) or a byte list of exactly 32 values. The comparison is
constant-time over the digest bytes. Malformed digests, invalid data, and data
larger than the 4096-byte limit return `no` instead of raising, so this helper is
safe to use with untrusted input.

```redblue
set digest to D.sha256("abc")
expect D.verify_sha256("abc", digest) to be yes
expect D.verify_sha256("abc", D.sha256_bytes("abc")) to be yes
expect D.verify_sha256("abcd", digest) to be no
```

## HMAC-SHA256

### `sha256_hmac(key, message)`

Returns the 32-byte HMAC-SHA256 tag as 64 lowercase hexadecimal digits. Keys
longer than the 64-byte SHA-256 block size are hashed first, as required by
RFC 2104. Keys shorter than 64 bytes are zero-padded. Keys may be up to 4096
bytes; keys of 4097 bytes or more raise a `crypto_sha256_hash:`-prefixed size
error.

```redblue
expect D.sha256_hmac("Jefe", "what do ya want for nothing?") to be "5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843"
```

### `sha256_hmac_bytes(key, message)` and `hmac_sha256(key, message)`

Return the raw 32-byte HMAC tag as a byte list.

### Incremental HMAC: `hmac_init`, `hmac_update`, `hmac_final`, `hmac_final_hex`

`hmac_init(key)` prepares the inner and outer pad states. `hmac_update(state,
message)` appends message bytes. `hmac_final(state)` returns the raw 32-byte tag
and `hmac_final_hex(state)` returns the hexadecimal form.

```redblue
set state to D.hmac_init("Jefe")
set state to D.hmac_update(state, "what do ya want ")
set state to D.hmac_update(state, "for nothing?")
expect D.hmac_final_hex(state) to be D.sha256_hmac("Jefe", "what do ya want for nothing?")
```

State records are ordinary data structures, not authenticated values. The library
validates their shape (hash words, buffered bytes, and lengths), including that
the buffered byte count is consistent with the total byte length, but a state
record is still forgeable by its creator. Do not accept or deserialize SHA or
HMAC state records from untrusted sources.

## Verification and constant-time comparison

### `verify_hmac(key, message, tag)`

Returns `yes` when `tag` is the HMAC-SHA256 tag of `message` under `key`, and
`no` otherwise. The argument order is always key, message, tag; the verifier does
not search for or reorder tag-shaped arguments. This prevents a malformed value
in another position from being mistaken for the tag.

`tag` may be either:

- a text value of exactly 64 hexadecimal digits; or
- a byte list of exactly 32 values.

Wrong-length, malformed, or non-tag arguments return `no` rather than raising.
The tag comparison does not return early when two same-length values differ at
an early byte.

```redblue
set tag to D.sha256_hmac("Jefe", "what do ya want for nothing?")
expect D.verify_hmac("Jefe", "what do ya want for nothing?", tag) to be yes
expect D.verify_hmac("Jefe", "what do ya want for nothing?", D.sha256_hmac_bytes("Jefe", "what do ya want for nothing?")) to be yes
expect D.verify_hmac("Jefe", "what do ya want for nothing?", "00" + text.slice(tag, 2, 62)) to be no
expect D.verify_hmac("Jefe", "what do ya want for nothing?", "abcd") to be no
```

### `constant_time_eq(first, second)`

Compares two text or byte-list values without an early return on byte content.
Unequal lengths produce `no`. The loop always runs over the longer of the two
inputs and folds every byte difference into one accumulator.

Malformed inputs raise a runtime error: both arguments must be text or a list of
whole-number byte values from `0` to `255`. In particular, `nothing`, records,
numbers, and byte lists containing invalid values are rejected rather than
returning `no`. Inputs larger than 4096 bytes also raise the package-prefixed
size error, which bounds the comparison loop for attacker-supplied data. Use
`verify_hmac` when a non-raising boolean result is required for an untrusted
tag.

```redblue
expect D.constant_time_eq([1, 2, 3], [1, 2, 3]) to be yes
expect D.constant_time_eq([1, 2, 3], [1, 2, 4]) to be no
expect D.constant_time_eq([1, 2], [1, 2, 3]) to be no
expect D.constant_time_eq("abc", [97, 98, 99]) to be yes
expect D.constant_time_eq("", "") to be yes
```

## Padding boundaries

The tests cover the empty message, the NIST one-block `"abc"` vector, the
two-block NIST sentence, and inputs of 55, 56, 63, 64, 65, 127, 128, 129, 1000,
and 4096 bytes. These exercise the `0x80` marker, zero fill, and the 64-bit
big-endian bit length on both sides of the 56-byte and 64-byte boundaries. The
4096-byte case is the documented input-size limit; one byte beyond it raises the
package-prefixed size error instead of exhausting the interpreter step budget.

HMAC tests cover the former 4032-byte inner-state boundary, the first formerly
rejected 4033-byte message, the documented 4096-byte maximum, a 4096-byte key,
and the 4097-byte rejections for both message and key. Additional hardening
tests exercise cumulative update limits, byte-index error reporting, malformed
HMAC state records, UTF-8/text versus byte-list equivalence, and a 4096-byte key
used with a 4096-byte message in both one-shot and streaming form.

## References

- FIPS PUB 180-4, Secure Hash Standard (SHS)
- RFC 6234, US Secure Hash Algorithms
- RFC 2104, HMAC: Keyed-Hashing for Message Authentication
- RFC 4231, Identifiers and Test Vectors for HMAC-SHA-224/256/384/512
