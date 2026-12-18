# crypto_sha256

SHA-256 digest and incremental hashing written in pure Redblue.

The implementation follows FIPS PUB 180-4 and RFC 6234. It uses only
Redblue integer arithmetic and text/list primitives: no native extensions,
FFI bindings, or external processes are involved.

## Install and import

The package publishes its module from `src/crypto_sha256.rb`; `modules/crypto_sha256.rb`
is the import path used by `rb test` and `rb run` from the package directory.

```redblue
import crypto_sha256 to C
```

Every function that accepts data takes either text, which is hashed as its
UTF-8 bytes, or a list of whole-number byte values from `0` to `255`.

## API

### `sha256_digest(data)`

Returns the 32-byte SHA-256 digest as a list of whole numbers from `0` to `255`.

```redblue
set digest to C.sha256_digest("abc")
expect length(digest) to be 32
expect hex.encode(digest) to be "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
```

### `sha256_hex(data)`

Returns the SHA-256 digest as 64 lowercase hexadecimal digits.

```redblue
expect C.sha256_hex("") to be "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
expect C.sha256_hex("abc") to be "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
expect C.sha256_hex([97, 98, 99]) to be C.sha256_hex("abc")
```

### `sha256_init()`

Starts an incremental hash and returns a state record. The same initial state
can be produced by passing `nothing` as the state to `sha256_update`.

```redblue
set state to C.sha256_init()
```

### `sha256_update(state, data)`

Returns a new state record with `data` appended. State records are immutable;
keep the returned value. `state` may be `nothing` to start from the empty
message. Complete 64-byte blocks are compressed as they arrive, and any
remainder is buffered for `sha256_final`.

```redblue
set state to C.sha256_update(nothing, "The quick brown ")
set state to C.sha256_update(state, "fox jumps over ")
set state to C.sha256_update(state, "the lazy dog")
expect hex.encode(C.sha256_final(state)) to be "d7a8fbb307d7809469ca9abcb0082e4f8d5651e46d3cdb762d02d0bf37c9e592"
```

An empty update is allowed and does not change the digest.

### `sha256_final(state)`

Finishes an incremental hash and returns the 32-byte digest as a list of whole
numbers. `state` may be `nothing` for the empty message. `sha256_final` does not
modify the state, so the same state can be finalised more than once.

```redblue
expect hex.encode(C.sha256_final(nothing)) to be "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
```

## Behaviour and edge cases

- The empty message hashes to `e3b0c442...2b855`, as specified by FIPS 180-4.
- Text is converted with UTF-8, so `"café"` hashes the five bytes
  `[99, 97, 102, 195, 169]`.
- A byte list must contain whole numbers in `0` to `255`; a negative,
  fractional, or out-of-range value is refused with a runtime error.
- Data that is neither text nor a byte list is refused with a runtime error.
- A state that is neither `nothing` nor a record returned by `sha256_init` /
  `sha256_update` is refused with a runtime error.
- Padding uses the standard `0x80` marker, zero fill, and a 64-bit big-endian
  bit length, so messages that end exactly on a block boundary are handled
  correctly.
- All arithmetic is pure Redblue. Since Redblue has no bitwise operators,
  XOR and AND are implemented with exact integer arithmetic, and 32-bit
  rotations are implemented with division and multiplication by powers of two.
  Every intermediate value stays within the exact integer range.
